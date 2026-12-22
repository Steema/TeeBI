unit BI.Web.Layout;

interface

uses BI.DataItem, BI.Summary, BI.Analyzer, BI.Drill;

type
  TBIWebLayout=record
    // Empty result means the caller should use the JSON import instead.
    class function PreviewURL(const Layout:string;
      const Page:string='https://berneda.com/layout.php'):string; static;
    // Folder is the root BIWeb source. Filter is an optional local field.
    class function Explore(const Source:TDataItem; const Folder:string;
      const Filter:string=''; const UserID:string=''):string; static;
    class function FromVisual(const Folder,UserID:string; const Plan:TBIVisual;
      const Filter:TDataItem=nil; const Drill:TBIDrill=nil):string; static;
    // Folder identifies the BIWeb table, including any |subtable suffix.
    class function Dashboard(const Folder,UserID:string; const Groups:TDataArray;
      const Measure:TDataItem; const Operation:TAggregate; const ByYear:Boolean=False; const Bins:Integer=0;
      const SeriesField:TDataItem=nil; const Style:TBIVisualStyle=TBIVisualStyle.Automatic;
      const Drill:TBIDrill=nil):string; static;
  end;

implementation

uses System.SysUtils, System.JSON, System.NetEncoding, BI.Arrays, BI.Expression;

class function TBIWebLayout.PreviewURL(const Layout,Page:string):string;
var Root:TJSONValue;
begin
  Root:=TJSONObject.ParseJSONValue(Layout);
  try
    if not (Root is TJSONObject) then
       raise EArgumentException.Create('Expected a layout object');
    result:=Page+'?json='+TNetEncoding.URL.Encode(Root.ToJSON);
    if Length(result)>8000 then result:='';
  finally
    Root.Free;
  end;
end;

class function TBIWebLayout.Explore(const Source:TDataItem; const Folder,Filter,UserID:string):string;
var Analyzer:TBIAnalyzer;
    Table,Control:TDataItem;
    Path:string;
begin
  Analyzer:=TBIAnalyzer.Create;
  try
    Analyzer.Tables(Source,Table);
    if Table=nil then raise EArgumentException.Create('No table to explore');
    Path:=Folder;
    if Table<>Source then Path:=Path+'|'+Table.Name;
    Control:=nil;
    if Filter<>'' then Control:=Table[Filter];
    result:=FromVisual(Path,UserID,Analyzer.Recommend(Table),Control);
  finally
    Analyzer.Free;
  end;
end;

class function TBIWebLayout.FromVisual(const Folder,UserID:string; const Plan:TBIVisual;
  const Filter:TDataItem; const Drill:TBIDrill):string;
var Groups:TDataArray;
    Value,Field:TDataItem;
begin
  Value:=Plan.Measure;
  // BIWeb requires a column for Count. Use only a complete column for row counts.
  if (Value<>nil) and Value.AsTable and (Plan.Aggregate=TAggregate.Count) then
    for Field in Value.Items.AsArray do
      if not Field.AsTable then
      begin
        Field.Load;
        if Field.Missing.Count=0 then
        begin
          Value:=Field;
          Break;
        end;
      end;
  if Filter<>nil then Groups.Add(Filter);
  Groups.Add(Plan.Axis);
  // The server reapplies the calendar path starting at the year.
  result:=Dashboard(Folder,UserID,Groups,Value,Plan.Aggregate,
    Plan.ByYear or ((Drill<>nil) and (Drill.Level>0) and
      (Drill.Query.Dimensions[0].DatePart<>TDateTimePart.None)),0,Plan.Series,Plan.Style,Drill);
end;

class function TBIWebLayout.Dashboard(const Folder,UserID:string;
  const Groups:TDataArray; const Measure:TDataItem; const Operation:TAggregate; const ByYear:Boolean; const Bins:Integer;
  const SeriesField:TDataItem; const Style:TBIVisualStyle; const Drill:TBIDrill):string;

  function Zone(const ID,Direction:string; Size:Integer; Parent:TJSONObject):TJSONObject;
  begin
    result:=TJSONObject.Create;
    if Parent<>nil then Parent.GetValue<TJSONArray>('children').AddElement(result);
    result.AddPair('id',ID);
    result.AddPair('direction',Direction);
    result.AddPair('size',TJSONNumber.Create(Size));
    result.AddPair('children',TJSONArray.Create);
  end;

  function FieldInfo(const Field:TDataItem; ForQuery:Boolean):TJSONObject;
  begin
    result:=TJSONObject.Create;
    if ForQuery then result.AddPair('field',Field.Name)
    else result.AddPair('name',Field.Name);
    if Field.Parent=Measure.Parent then
      result.AddPair('path',TJSONArray.Create.Add(Field.Parent.Name).Add(Field.Name))
    else
      result.AddPair('path',TJSONArray.Create.Add(Measure.Parent.Name).Add(Field.Parent.Name).Add(Field.Name));
    result.AddPair('kind',Field.Kind.ToString);
  end;

  function DrillParameters:string;
  var Filters:TJSONArray;
      Key:TBIDrillKey;
      Item:TJSONObject;
      Calendar,Value:string;
  begin
    result:='';
    if (Drill=nil) or (Drill.Level=0) then Exit;
    Filters:=TJSONArray.Create;
    try
      for Key in Drill.SelectedKeys do
      begin
        if Key.Values.Missing[Key.Row] then
          raise EArgumentException.Create('Cannot export a missing drill key');
        if Key.Part<>TDateTimePart.None then
        begin
          if Key.Field<>Groups[High(Groups)] then
            raise EArgumentException.Create('Unexpected calendar axis');
          if Calendar<>'' then Calendar:=Calendar+'/';
          Calendar:=Calendar+IntToStr(Key.Values.Int32Data[Key.Row]);
        end
        else
        begin
          case Key.Values.Kind of
            dkText: Value:=Key.Values.TextData[Key.Row];
            dkInt32: Value:=IntToStr(Key.Values.Int32Data[Key.Row]);
            dkInt64: Value:=IntToStr(Key.Values.Int64Data[Key.Row]);
          else
            raise EArgumentException.Create('Unsupported drill key: '+Key.Field.Name);
          end;
          // BIWeb interprets a leading @ as a parameter reference.
          if Value.StartsWith('@') then
            raise EArgumentException.Create('Cannot export a parameter as a drill value');
          Item:=FieldInfo(Key.Field,True);
          Filters.AddElement(Item);
          Item.AddPair('logic','and').AddPair('comparator','equal');
          Item.AddPair('operandType','value').AddPair('operand',Value);
        end;
      end;
      if Filters.Count>0 then result:='&filters='+TNetEncoding.URL.Encode(Filters.ToJSON);
      if Calendar<>'' then result:=result+'&calendarpath='+Calendar;
    finally
      Filters.Free;
    end;
  end;

  function Parameter(const Field:TDataItem; IsMeasure:Boolean; Split:TDataItem=nil; Grid:Boolean=False):string;
  var Item:TJSONObject;
  begin
    Item:=FieldInfo(Field,True);
    try
      if IsMeasure then Item.AddPair('operation',LowerCase(Operation.ToString))
      else
      begin
        Item.AddPair('direccio','vertical');
        if Bins>0 then Item.AddPair('bins',TJSONNumber.Create(Bins));
        if ByYear and (Field.Kind=dkDateTime) then Item.AddPair('dateFormat','Year');
      end;
      result:='['+Item.ToJSON;
      if Split<>nil then
      begin
        FreeAndNil(Item);
        Item:=FieldInfo(Split,True);
        if Grid then Item.AddPair('direccio','vertical')
        else Item.AddPair('direccio','horizontal');
        result:=result+','+Item.ToJSON;
      end;
      result:=TNetEncoding.URL.Encode(result+']');
    finally
      Item.Free;
    end;
  end;

  // The viewer sums disjoint calendar buckets. Averages and ratios must
  // stay on the original server query. Bound the largest dense calendar.
  function DetailGrain(const Axis:TDataItem):string;
  var Year,Month,Day,First,Last:Word;
      R:Integer;
      Daily:Boolean;
  begin
    result:='';
    if not ByYear or (Axis.Kind<>dkDateTime) or
       (Operation<>TAggregate.Sum) or (Measure.Additivity=daNonAdditive) then Exit;
    First:=High(Word);
    Last:=0;
    Daily:=False;
    Axis.Load;
    for R:=0 to Axis.Count-1 do
      if not Axis.Missing[R] then
      begin
        DecodeDate(Axis.DateTimeData[R],Year,Month,Day);
        if Year<First then First:=Year;
        if Year>Last then Last:=Year;
        if Day<>1 then Daily:=True;
      end;
    if (Last=0) or (Last-First>=100) then Exit;
    if Daily and (Last-First<25) then result:='Day' else result:='Month';
    if (Drill<>nil) and (Drill.Level>0) and
       ((Drill.Query.Dimensions[0].DatePart=TDateTimePart.DayOfMonth) or
        ((result='Month') and (Drill.Query.Dimensions[0].DatePart=TDateTimePart.Month))) then
      result:='';
  end;

var Root,Controls,Views,Node,Info:TJSONObject;
    DetailFields,Choices:TDataArray;
    Levels:TJSONArray;
    I,N:Integer;
    URL,ChartURL,Measures,Grain:string;
    Grid:Boolean;
    Plan:TBIVisual;
    Field:TDataItem;
begin
  if (Trim(Folder)='') or (Length(Groups)=0) or (Measure=nil) or
     (Measure.Parent=nil) or Measure.AsTable then
     raise EArgumentException.Create('A BIWeb folder, groups and one measure are required');
  for Field in Groups do
    if (Field=nil) or Field.AsTable or not Assigned(Field.Parent) or
       ((Field.Parent<>Measure.Parent) and not TBIDrill.UniqueTables(Measure.Parent).Exists(Field.Parent)) then
      raise EArgumentException.Create('Expected a local or unambiguous master dimension');

  if (Bins<0) or (Bins>1000) or ((Bins>0) and not Groups[High(Groups)].Kind.IsNumeric) then
    raise EArgumentException.Create('BIWeb histogram requires a numeric group and 1..1000 bins');
  URL:='/bi/?folder='+TNetEncoding.URL.Encode(Folder);
  if UserID<>'' then URL:=URL+'&user_id='+TNetEncoding.URL.Encode(UserID);
  URL:=URL+DrillParameters;
  N:=High(Groups);
  Measures:='&measures='+Parameter(Measure,True);
  ChartURL:=URL;
  URL:=URL+'&rows='+Parameter(Groups[N],False)+Measures;
  if (SeriesField<>nil) and (SeriesField.AsTable or (SeriesField=Groups[N]) or (Bins<>0) or
     ((SeriesField.Parent<>Measure.Parent) and not TBIDrill.UniqueTables(Measure.Parent).Exists(SeriesField.Parent))) then
    raise EArgumentException.Create('Expected an unambiguous series field');
  Plan:=TBIAnalyzer.Visual(Groups[N],SeriesField,Measure,Operation,ByYear);
  if Style<>TBIVisualStyle.Automatic then
  begin
    if not (Style in Plan.Available) then raise EArgumentException.Create('Incompatible chart style');
    Plan.Style:=Style;
  end;
  Grid:=Plan.Style in [TBIVisualStyle.Surface,TBIVisualStyle.Tower];
  if SeriesField=nil then ChartURL:=URL
  else ChartURL:=ChartURL+'&rows='+Parameter(Groups[N],False,SeriesField,Grid)+Measures;
  if Grid then
  begin
    ChartURL:=ChartURL+'&mode=3d&xyzmode=xyz&series=';
    if Plan.Style=TBIVisualStyle.Surface then ChartURL:=ChartURL+'surface'
    else ChartURL:=ChartURL+'tower';
    ChartURL:=ChartURL+'&view3d=true&legend=false'+
      '&max='+IntToStr(Measure.Count)+'&chartx='+TNetEncoding.URL.Encode(Groups[N].Name)+
      '&charty='+TNetEncoding.URL.Encode(Operation.ToString+' of '+Measure.Name)+
      '&chartz='+TNetEncoding.URL.Encode(SeriesField.Name);
  end
  else if (SeriesField<>nil) or (Style<>TBIVisualStyle.Automatic) or ByYear then
  begin
    case Plan.Style of
      TBIVisualStyle.Lines: ChartURL:=ChartURL+'&series=line';
      TBIVisualStyle.Areas,TBIVisualStyle.StackedAreas: ChartURL:=ChartURL+'&series=area';
    else ChartURL:=ChartURL+'&series=bar';
    end;
    ChartURL:=ChartURL+'&direction=rows';
    if SeriesField<>nil then ChartURL:=ChartURL+'&marks=false';
    case Plan.Style of
      TBIVisualStyle.StackedBars,TBIVisualStyle.StackedAreas: ChartURL:=ChartURL+'&stacked=yes';
      TBIVisualStyle.PercentBars: ChartURL:=ChartURL+'&stacked=100';
      TBIVisualStyle.Bars: if SeriesField<>nil then ChartURL:=ChartURL+'&stacked=side';
    end;
  end;
  Root:=Zone('root','vertical',100,nil);
  try
    if N>0 then
    begin
      Controls:=Zone('filters','horizontal',18,Root);
      for I:=0 to N-1 do
      begin
        Node:=Zone('filter'+IntToStr(I),'vertical',100 div N+Ord(I<100 mod N),Controls);
        Node.AddPair('contentKind','data');
        Node.AddPair('controlType','select');
        Node.AddPair('title',Groups[I].Name);
        Info:=FieldInfo(Groups[I],False);
        Node.AddPair('field',Info);
        Info.AddPair('source',TJSONObject.Create.AddPair('folder',Folder).AddPair('userId',UserID));
      end;
      Views:=Zone('views','horizontal',82,Root);
    end
    else
      Views:=Zone('views','horizontal',100,Root);
    if not Grid and ((SeriesField=nil) or (SeriesField.Kind=dkText)) and
       (Bins=0) and (Operation=TAggregate.Sum) and
       (Measure.Additivity<>daNonAdditive) then
    begin
      DetailFields:=TBIDrill.MasterPath(Measure.Parent,Groups[N]);
      if (SeriesField<>nil) and DetailFields.Exists(SeriesField) then DetailFields:=nil;
      Choices:=TBIDrill.MasterChoices(Measure.Parent,Groups[N],SeriesField,Groups,DetailFields);
      if (Length(DetailFields)=0) and (Length(Choices)>0) then
      begin
        DetailFields.Add(Choices[0]);
        Delete(Choices,0,1);
      end;
      if Length(DetailFields)>0 then
      begin
        Levels:=TJSONArray.Create;
        Info:=TJSONObject.Create.AddPair('levels',Levels).AddPair('renderer','teechart');
        Views.AddPair('drill',Info);
        for Field in DetailFields do
          Levels.AddElement(FieldInfo(Field,True).AddPair('direccio','vertical'));
        if Length(Choices)>0 then
        begin
          Levels:=TJSONArray.Create;
          Info.AddPair('choices',Levels);
          for Field in Choices do
            Levels.AddElement(FieldInfo(Field,True).AddPair('direccio','vertical'));
        end;
      end;
    end;
    Grain:=DetailGrain(Groups[N]);
    if Grain<>'' then Views.AddPair('drill',TJSONObject.Create.AddPair('grain',Grain).AddPair('renderer','teechart'));
    Zone('chart','vertical',60,Views).AddPair('url',ChartURL+'&format=.png');
    Zone('table','vertical',40,Views).AddPair('url',URL+'&format=table');
    result:=Root.Format(2);
  finally
    Root.Free;
  end;
end;

end.
