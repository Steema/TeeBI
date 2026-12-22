unit BI.Drill;

interface

uses BI.Arrays, BI.DataItem, BI.Query, BI.DataSource, BI.Expression;

type
  TBIDrillKey=record
    Field,Values:TDataItem;
    Row:TInteger;
    Part:TDateTimePart;
  end;

  // Source tables must remain alive and unchanged throughout the session.
  // The direct root is borrowed. The session owns all calculated views.
  TBIDrill=class
  private
    type
      TLevel=record
        Query:TBIQuery;
        Data:TDataItem;
        Source:TDataItem;
        Rows:TCursorIndex;
        CalendarYear:Integer;
        ParentRow:TInteger;
      end;
    var
      FLevels:array of TLevel;
      FTables:TDataArray;
      FSeriesField:TDataItem;

    procedure PushRows(const ADetail:TDataItem; const Rows:TCursorIndex);
    function KeysFor(const ADetail:TDataItem):TDataArray;
    procedure Push(const AQuery:TBIQuery);
    function NextQuery(const ADimension:TDataItem; const ARow:TInteger;
                       const ANext:TDataItem):TBIQuery;
    procedure Pop;
    function ResolveKeys(const AKeys:TDataArray; const ARow:TInteger;
                         const ADetail:TDataItem; out Masters,Details:TDataArray):Boolean;
    function ResolveRow(const ADimension,ANext:TDataItem; const ARow:TInteger;
                        out AIndex:Integer):Boolean;
    function GetQuery:TBIQuery;
    function SingleDimension:TDataItem;
    function DimensionTables(const ADimension:TDataItem):TDataArray;
    function GetData:TDataItem;
  public
    constructor Create(const AQuery:TBIQuery; const ASeriesField:TDataItem=nil); overload;
    constructor Create(const AData:TDataItem; const ATables:TDataArray=nil); overload;
    destructor Destroy; override;

    class function UniqueTables(const Fact:TDataItem):TDataArray; static;
    class function DetailTables(const Table:TDataItem; const DimensionField:TDataItem=nil):TDataArray; static;
    class function MasterChoices(const Fact,Axis,SeriesField:TDataItem;
      const Groups,Levels:TDataArray):TDataArray; static;
    class function MasterPath(const Fact,Axis:TDataItem):TDataArray; static;
    class function MasterDimensions(const AKey:TDataItem):TDataArray; static;
    class function MasterGroups(const AKey,AField:TDataItem;
      const ARows:TCursorIndex):TArray<TCursorIndex>; static;

    // Direct choices only. Down also accepts a unique indirect route.
    function Candidates(const ARow:TInteger):TDataArray; overload;
    function Candidates(const ADimension:TDataItem; const ARow:TInteger):TDataArray; overload;
    function Down(const ARow:TInteger):Boolean; overload;
    function Down(const ARow:TInteger; const ADetail:TDataItem):Boolean; overload;

    function CanDown(const ADimension:TDataItem; const ARow:TInteger):Boolean; overload;
    function CanDown(const AKeys:TDataArray; const ARow:TInteger;
                     const ADetail:TDataItem):Boolean; overload;
    function Down(const AKeys:TDataArray; const ARow:TInteger;
                  const ADetail:TDataItem):Boolean; overload;
    function Down(const ADimension:TDataItem; const ARow:TInteger;
                  const ANext:TDataItem=nil):Boolean; overload;
    // Query only. Caller owns the result. Leaves the history untouched.
    function Preview(const ADimension:TDataItem; const ARow:TInteger;
                     const ANext:TDataItem):TDataItem;
    property SeriesField:TDataItem read FSeriesField;
    class procedure ApplyCalendarPath(const Q:TBIQuery; const Path:array of Integer); static;
    function SelectedKeys:TArray<TBIDrillKey>;
    function NextDatePart:TDateTimePart;
    function Level:Integer;
    function CanUp:Boolean;
    function Up:Boolean;
    procedure Reset;

    property Query:TBIQuery read GetQuery;
    property Data:TDataItem read GetData;
  end;

implementation

uses Classes, SysUtils, BI.Expressions, BI.Expression.Filter, BI.Summary;

type
  TFilterAccess=class(TBIFilter);

constructor TBIDrill.Create(const AData:TDataItem; const ATables:TDataArray);
begin
  inherited Create;
  if (AData=nil) or not AData.AsTable then
     raise EArgumentException.Create('A drill root must be a table');
  AData.Load;
  if ATables<>nil then
     FTables:=ATables.Copy
  else
  if (AData.Parent<>nil) and not AData.Parent.AsTable then
     FTables:=AData.Parent.Items.AsArray.Copy;
  SetLength(FLevels,1);
  FLevels[0].Source:=AData;
  FLevels[0].Data:=AData;
end;

constructor TBIDrill.Create(const AQuery:TBIQuery; const ASeriesField:TDataItem);
var Q:TBIQuery;
begin
  inherited Create;
  if (ASeriesField<>nil) and ((AQuery.Dimensions.Count<>2) or
     (AQuery.Dimensions[1].Data<>ASeriesField) or (AQuery.Dimensions[0].Data=ASeriesField)) then
    raise EArgumentException.Create('Expected an axis followed by the series field');
  FSeriesField:=ASeriesField;
  Q:=TBIQuery.Create(nil);
  try
    Q.Assign(AQuery);
    Push(Q);
  except
    Q.Free;
    raise;
  end;
end;

destructor TBIDrill.Destroy;
begin
  while Length(FLevels)>0 do
    Pop;

  inherited;
end;

procedure TBIDrill.Push(const AQuery:TBIQuery);
var D:TDataItem;
begin
  D:=AQuery.Calculate;
  try
    SetLength(FLevels,Length(FLevels)+1);
    FLevels[Level].Query:=AQuery;
    FLevels[Level].Data:=D;
  except
    D.Free;
    raise;
  end;
end;

procedure TBIDrill.Pop;
begin
  if Data<>FLevels[Level].Source then
     Data.Free;
  Query.Free;
  SetLength(FLevels,Level);
end;

function TBIDrill.Level:Integer;
begin
  result:=High(FLevels);
end;

function TBIDrill.GetData:TDataItem;
begin
  result:=FLevels[Level].Data;
end;

function TBIDrill.GetQuery:TBIQuery;
begin
  result:=FLevels[Level].Query;
end;

function TBIDrill.CanUp:Boolean;
begin
  result:=Level>0;
end;

function TBIDrill.Up:Boolean;
begin
  result:=CanUp;
  if result then
     Pop;
end;

procedure TBIDrill.Reset;
begin
  while CanUp do
    Pop;
end;

function TBIDrill.KeysFor(const ADetail:TDataItem):TDataArray;
var Field,Master:TDataItem;
begin
  result:=nil;
  if (ADetail=nil) or not ADetail.AsTable or (Query<>nil) then
     Exit;
  ADetail.Load;
  for Field in ADetail.Items.AsArray do
  begin
    Master:=Field.Master;
    if (Master<>nil) and (Master.Parent=FLevels[Level].Source) then
       result.Add(Master);
  end;
end;

function TBIDrill.SingleDimension:TDataItem;
var I:Integer;
begin
  if (Level=0) and (FSeriesField<>nil) then Exit(Query.Dimensions[0].Data);
  result:=nil;
  for I:=0 to Query.Dimensions.Count-1 do
      if Query.Dimensions[I].Enabled then
      begin
        if result<>nil then Exit(nil);
        result:=Query.Dimensions[I].Data;
      end;
end;

function CompatibleKeys(const A,B:TDataItem):Boolean;
begin
  result:=(A.Kind=B.Kind) or (A.Kind.IsNumeric and B.Kind.IsNumeric);
end;

class function TBIDrill.UniqueTables(const Fact:TDataItem):TDataArray;
var Seen,Ambiguous:TDataArray;

  // Visit at most twice. A second path also makes all its ancestors ambiguous.
  procedure Visit(const Table:TDataItem);
  var Field,Key,Parent:TDataItem;
      Parents,Keys,Invalid:TDataArray;
  begin
    if (Table=nil) or not Table.AsTable or Ambiguous.Exists(Table) then Exit;
    if Seen.Exists(Table) then Ambiguous.Add(Table) else Seen.Add(Table);
    for Field in Table.Items.AsArray do
    begin
      Key:=Field.Master;
      if Key=nil then Continue;
      Parent:=Key.Parent;
      // A self-reference adds no new dimension table. Do not lose local fields.
      if Parent=Table then Continue;
      if Keys.Exists(Key) or not CompatibleKeys(Field,Key) then Invalid.Add(Parent);
      Keys.Add(Key);
      if not Parents.Exists(Parent) then Parents.Add(Parent);
    end;
    for Parent in Parents do
    begin
      Visit(Parent);
      if Invalid.Exists(Parent) then Visit(Parent);
    end;
  end;

var Table:TDataItem;
begin
  result:=nil;
  Visit(Fact);
  for Table in Seen do
      if not Ambiguous.Exists(Table) then result.Add(Table);
end;

// Include the selected table first, then its details in breadth-first order.
// Validate the whole path from each fact, including any external dimension.
class function TBIDrill.DetailTables(const Table,DimensionField:TDataItem):TDataArray;
var Queue,Reachable:TDataArray;
    Fact,Child,Field:TDataItem;
    I:Integer;
begin
  result:=nil;
  if (Table=nil) or not Table.AsTable then Exit;
  Queue.Add(Table);
  I:=0;
  while I<Length(Queue) do
  begin
    Fact:=Queue[I];
    Inc(I);
    Reachable:=UniqueTables(Fact);
    if not Reachable.Exists(Table) or
       ((DimensionField<>nil) and not Reachable.Exists(DimensionField.Parent)) then Continue;
    result.Add(Fact);
    if Table.Parent<>nil then
      for Child in Table.Parent.Items.AsArray do
        if Child.AsTable and not Queue.Exists(Child) then
          for Field in Child.Items.AsArray do
            if (Field.Master<>nil) and (Field.Master.Parent=Fact) then
            begin
              Queue.Add(Child);
              Break;
            end;
  end;
end;

  function CaptionField(const Table,Previous:TDataItem):TDataItem;
  var Field:TDataItem;
      Rank,Best,Common:Integer;
  begin
    result:=nil;
    Best:=0;
    for Field in Table.Items.AsArray do
      if (Field.Kind=dkText) and not Field.Primary and (Field.Master=nil) then
      begin
        Rank:=1;
        if SameText(Field.Name,Previous.Name) then Rank:=MaxInt
        else if Field.Name.EndsWith('Name',True) or Field.Name.EndsWith('Nom',True) then
        begin
          Common:=0;
          while (Common<Length(Field.Name)) and (Common<Length(Previous.Name)) and
                (Field.Name[Common+1]=Previous.Name[Common+1]) do Inc(Common);
          Rank:=2+Common;
        end;
        if Rank>Best then
        begin
          Best:=Rank;
          result:=Field;
        end
        else if Rank=Best then result:=nil;
      end;
  end;

// Offer independent, directly linked dimensions with a unique route and caption.
class function TBIDrill.MasterChoices(const Fact,Axis,SeriesField:TDataItem;
  const Groups,Levels:TDataArray):TDataArray;
var Tables,Used:TDataArray;
    Key,Field,Table:TDataItem;
begin
  result:=nil;
  if (Fact=nil) or (Axis=nil) or (Axis.Kind<>dkText) then Exit;
  Tables:=UniqueTables(Fact);
  if not Tables.Exists(Axis.Parent) then Exit;
  for Field in Groups do Used.Add(Field.Parent);
  for Field in Levels do Used.Add(Field.Parent);
  if SeriesField<>nil then Used.Add(SeriesField.Parent);
  for Key in Fact.Items.AsArray do
    if Key.Master<>nil then
    begin
      Table:=Key.Master.Parent;
      if (Table=Fact) or Used.Exists(Table) or not Tables.Exists(Table) then Continue;
      Used.Add(Table);
      Field:=CaptionField(Table,Axis);
      if Field<>nil then result.Add(Field);
    end;
end;

// Walk the unique Master route back towards the fact. Never guess a branch
// or pick between equally plausible labels (e.g. translated names).
class function TBIDrill.MasterPath(const Fact,Axis:TDataItem):TDataArray;

var Tables:TDataArray;
    Current,Child,Table,Key:TDataItem;
begin
  result:=nil;
  if (Axis=nil) or (Axis.Kind<>dkText) or (Axis.Parent=Fact) then Exit;
  Tables:=UniqueTables(Fact);
  if not Tables.Exists(Axis.Parent) then Exit;
  Current:=Axis;
  while Length(result)<Length(Tables) do
  begin
    Child:=nil;
    for Table in Tables do
      if Table<>Current.Parent then
        for Key in Table.Items.AsArray do
          if (Key.Master<>nil) and (Key.Master.Parent=Current.Parent) then
          begin
            if (Child<>nil) and (Child<>Table) then Exit;
            Child:=Table;
          end;
    if (Child=nil) or (Child=Fact) then Exit;
    Current:=CaptionField(Child,Current);
    if (Current=nil) or result.Exists(Current) then Exit;
    result.Add(Current);
  end;
end;

class function TBIDrill.MasterDimensions(const AKey:TDataItem):TDataArray;
var Tables,Branch,Keys:TDataArray;
    Table,Field:TDataItem;
begin
  result:=nil;
  if (AKey=nil) or (AKey.Master=nil) then Exit;
  Tables:=UniqueTables(AKey.Parent);
  Branch:=UniqueTables(AKey.Master.Parent);
  for Table in Tables do
      for Field in Table.Items.AsArray do
          if Field.Master<>nil then Keys.Add(Field.Master);
  for Table in Branch do
      if Tables.Exists(Table) then
         for Field in Table.Items.AsArray do
             if (Field.Kind in [dkInt32,dkInt64,dkText,dkBoolean]) and
                not Keys.Exists(Field) and (Field.Master=nil) then
                result.Add(Field);
end;

class function TBIDrill.MasterGroups(const AKey,AField:TDataItem;
  const ARows:TCursorIndex):TArray<TCursorIndex>;
var Hops:TDataHops;
    I,N,Row,MasterRow:TInteger;
    Bin:TNativeInteger;
    Counts:TCursorIndex;
begin
  result:=nil;
  if (AKey=nil) or (AField=nil) or (AKey.Parent=nil) or
     not UniqueTables(AKey.Parent).Exists(AField.Parent) then Exit;
  AKey.Parent.Load;
  AField.Load;
  AField.Stats;
  Hops:=TDataHops.Create;
  try
    Hops.Main:=AKey.Parent;
    Hops.Add(AField.Parent);
    Hops.Init;
    if not Hops.Valid then Exit;
    SetLength(result,AField.DataMap.Count);
    SetLength(Counts,Length(result));
    if ARows=nil then N:=AKey.Count else N:=Length(ARows);
    for I:=0 to N-1 do
    begin
      if ARows=nil then Row:=I else Row:=ARows[I];
      Hops.Invalidate(Row);
      MasterRow:=Hops.Hops[0].Index;
      if (MasterRow<0) or (MasterRow>=AField.Count) or AField.Missing[MasterRow] then Continue;
      if AField.FindInMap(MasterRow,Bin) then
      begin
        if Counts[Bin]=Length(result[Bin]) then
           SetLength(result[Bin],2*Counts[Bin]+4);
        result[Bin][Counts[Bin]]:=Row;
        Inc(Counts[Bin]);
      end;
    end;
    for I:=0 to High(result) do SetLength(result[I],Counts[I]);
  finally
    Hops.Free;
  end;
end;

function TBIDrill.DimensionTables(const ADimension:TDataItem):TDataArray;
var Fact,Table,Measure:TDataItem;
    I:Integer;
begin
  result:=nil;
  Fact:=nil;
  for I:=0 to Query.Measures.Count-1 do
      if Query.Measures[I].Enabled then
      begin
        Measure:=Query.Measures[I].RealData;
        if Measure=nil then Continue;
        if Measure.AsTable then Table:=Measure else Table:=Measure.Parent;
        if (Fact<>nil) and (Fact<>Table) then Exit;
        Fact:=Table;
      end;
  if Fact=nil then Fact:=ADimension.Parent;
  result:=UniqueTables(Fact);
end;

function FinerPart(Part:TDateTimePart):TDateTimePart;
begin
  case Part of
    TDateTimePart.Year: result:=TDateTimePart.Quarter;
    TDateTimePart.Quarter: result:=TDateTimePart.Month;
    TDateTimePart.Month: result:=TDateTimePart.DayOfMonth;
  else
    result:=TDateTimePart.None;
  end;
end;

// Borrow the original cells, including the series removed from the child query.
function TBIDrill.SelectedKeys:TArray<TBIDrillKey>;
var L,I,Col,N:Integer;
    Q:TBIQuery;
begin
  result:=nil;
  for L:=0 to Level-1 do
  begin
    Q:=FLevels[L].Query;
    if Q=nil then raise EArgumentException.Create('Expected a query drill');
    Col:=0;
    for I:=0 to Q.Dimensions.Count-1 do
      if Q.Dimensions[I].Enabled then
      begin
        N:=Length(result);
        SetLength(result,N+1);
        result[N].Field:=Q.Dimensions[I].Data;
        result[N].Values:=FLevels[L].Data.Items[Col];
        result[N].Row:=FLevels[L+1].ParentRow;
        result[N].Part:=Q.Dimensions[I].DatePart;
        Inc(Col);
      end;
  end;
end;

function TBIDrill.NextDatePart:TDateTimePart;
begin
  if (Query=nil) or (SingleDimension=nil) then Exit(TDateTimePart.None);
  result:=FinerPart(Query.Dimensions[0].DatePart);
end;

function TBIDrill.Candidates(const ADimension:TDataItem; const ARow:TInteger):TDataArray;
var Field,Table:TDataItem;
    Excluded,Tables:TDataArray;
    I,J,Index:Integer;
    Q:TBIQuery;
begin
  result:=nil;
  if not ResolveRow(ADimension,nil,ARow,Index) or (ADimension.Parent=nil) then
     Exit;
  if Query.Dimensions[Index].DatePart<>TDateTimePart.None then
  begin
    result.Add(ADimension);
    Exit;
  end;

  // Every active dimension contributes a restriction, including sibling axes.
  for I:=0 to Level do
  begin
    Q:=FLevels[I].Query;
    for J:=0 to Q.Dimensions.Count-1 do
        if Q.Dimensions[J].Enabled then
           Excluded.Add(Q.Dimensions[J].Data);
  end;
  for I:=0 to Query.Measures.Count-1 do
      if Query.Measures[I].Enabled then
         Excluded.Add(Query.Measures[I].Data);

  Tables:=DimensionTables(ADimension);
  // Hide both ends of a join when offering descriptive dimensions.
  for Table in Tables do
      for Field in Table.Items.AsArray do
          if Field.Master<>nil then
          begin
            Excluded.Add(Field);
            Excluded.Add(Field.Master);
          end;
  for Table in Tables do
      for Field in Table.Items.AsArray do
          if (Field.Kind<>dkUnknown) and not Excluded.Exists(Field) and
             (TSummaryItem.GuessType(Field)<>TSummaryItemType.Measure) then
             result.Add(Field);
end;

function TBIDrill.Candidates(const ARow:TInteger):TDataArray;
var Table:TDataItem;
begin
  if Query<>nil then Exit(Candidates(SingleDimension,ARow));
  result:=nil;
  if (ARow<0) or (ARow>=Data.Count) then
     Exit;
  for Table in FTables do
      if not result.Exists(Table) and CanDown(KeysFor(Table),ARow,Table) then
         result.Add(Table);
end;

function TBIDrill.Down(const ARow:TInteger):Boolean;
var Choices:TDataArray;
begin
  if Query<>nil then Exit(Down(SingleDimension,ARow));
  Choices:=Candidates(ARow);
  result:=(Length(Choices)=1) and Down(KeysFor(Choices[0]),ARow,Choices[0]);
end;

function TBIDrill.Down(const ARow:TInteger; const ADetail:TDataItem):Boolean;
var Source:TDataItem;
    Path:TDataArray;
    Routes:Integer;

  // THops takes the first path it finds. Reject ambiguous paths beforehand.
  procedure Visit(const Table:TDataItem);
  var Field,Master,Parent:TDataItem;
      Parents,Keys:TDataArray;
      I:Integer;
  begin
    if Table=Source then
    begin
      Inc(Routes);
      Exit;
    end;
    if (Table=nil) or not Table.AsTable or (Routes>1) then
       Exit;
    if Path.Exists(Table) then
    begin
      Routes:=2;
      Exit;
    end;
    for I:=0 to Level-1 do
        if FLevels[I].Source=Table then
        begin
          Routes:=2;
          Exit;
        end;

    Table.Load;
    Path.Add(Table);
    for Field in Table.Items.AsArray do
    begin
      Master:=Field.Master;
      if Master=nil then
         Continue;
      Parent:=Master.Parent;
      if Keys.Exists(Master) or not CompatibleKeys(Field,Master) or (Parent=nil) then
      begin
        Routes:=2;
        Break;
      end;
      Keys.Add(Master);
      if not Parents.Exists(Parent) then
         Parents.Add(Parent);
    end;
    for Parent in Parents do
        Visit(Parent);
    SetLength(Path,Length(Path)-1);
  end;

var Keys:TDataArray;
    Hops:TDataHops;
    Rows:TCursorIndex;
    I,N,Selected:TInteger;
begin
  if Query<>nil then
     Exit((ADetail<>nil) and Down(SingleDimension,ARow,ADetail));
  result:=False;
  Source:=FLevels[Level].Source;
  if (Source=nil) or (ADetail=nil) or (ADetail=Source) or
     (ARow<0) or (ARow>=Data.Count) then
     Exit;
  Keys:=KeysFor(ADetail);
  if Keys<>nil then
     Exit(Down(Keys,ARow,ADetail));

  Routes:=0;
  Visit(ADetail);
  if Routes<>1 then
     Exit;
  Selected:=ARow;
  if Level>0 then
     Selected:=FLevels[Level].Rows[ARow];
  Hops:=TDataHops.Create;
  try
    Hops.Main:=ADetail;
    Hops.Add(Source);
    Hops.Init;
    if not Hops.Valid then
       Exit;
    SetLength(Rows,ADetail.Count);
    N:=0;
    for I:=0 to ADetail.Count-1 do
    begin
      Hops.Invalidate(I);
      if Hops.Hops[0].Index=Selected then
      begin
        Rows[N]:=I;
        Inc(N);
      end;
    end;
    SetLength(Rows,N);
    PushRows(ADetail,Rows);
    result:=True;
  finally
    Hops.Free;
  end;
end;

function TBIDrill.ResolveKeys(const AKeys:TDataArray; const ARow:TInteger;
                              const ADetail:TDataItem; out Masters,Details:TDataArray):Boolean;
var Source,Key,Field,Master:TDataItem;
    I:Integer;
begin
  result:=False;
  Masters:=nil;
  Details:=nil;
  Source:=FLevels[Level].Source;
  if (Source=nil) or (ADetail=nil) or not ADetail.AsTable or
     (Length(AKeys)=0) or (ARow<0) or (ARow>=Data.Count) then
     Exit;

  for I:=0 to Level do
      if (FLevels[I].Source=ADetail) or (FLevels[I].Data=ADetail) then
         Exit;

  for Key in AKeys do
  begin
    I:=Data.Items.AsArray.IndexOf(Key);
    if I<0 then
       I:=Source.Items.AsArray.IndexOf(Key);
    if (I<0) or Masters.Exists(Source.Items[I]) or Data.Items[I].Missing[ARow] then
       Exit;
    Masters.Add(Source.Items[I]);
  end;

  // Match each detail field to its key, regardless of column order.
  ADetail.Load;
  SetLength(Details,Length(Masters));
  for Field in ADetail.Items.AsArray do
  begin
    Master:=Field.Master;
    if (Master=nil) or (Master.Parent<>Source) then
       Continue;
    I:=Masters.IndexOf(Master);
    if (I<0) or (Details[I]<>nil) or not CompatibleKeys(Field,Master) or
       (Field.Kind=dkUnknown) then
       Exit;
    Details[I]:=Field;
  end;

  for I:=0 to High(Masters) do
  begin
    if Details[I]=nil then
       Exit;
    // A row in the filtered view need not have the same index in Source.
    Masters[I]:=Data.Items[Source.Items.AsArray.IndexOf(Masters[I])];
  end;
  result:=True;
end;

function TBIDrill.CanDown(const AKeys:TDataArray; const ARow:TInteger;
                          const ADetail:TDataItem):Boolean;
var Masters,Details:TDataArray;
begin
  result:=ResolveKeys(AKeys,ARow,ADetail,Masters,Details);
end;

function TBIDrill.Down(const AKeys:TDataArray; const ARow:TInteger;
                       const ADetail:TDataItem):Boolean;
var Masters,Details:TDataArray;
    Rows:TCursorIndex;
begin
  result:=ResolveKeys(AKeys,ARow,ADetail,Masters,Details);
  if not result then
     Exit;

  Rows:=TDataCursor.DetailIndex(ADetail,Masters,Details,ARow);
  PushRows(ADetail,Rows);
end;

procedure TBIDrill.PushRows(const ADetail:TDataItem; const Rows:TCursorIndex);
var View:TDataItem;
begin
  View:=TDataClone.Clone(ADetail,Rows);
  try
    SetLength(FLevels,Length(FLevels)+1);
    FLevels[Level].Source:=ADetail;
    FLevels[Level].Rows:=Rows;
    FLevels[Level].Data:=View;
  except
    View.Free;
    raise;
  end;
end;

function TBIDrill.ResolveRow(const ADimension,ANext:TDataItem; const ARow:TInteger;
                             out AIndex:Integer):Boolean;
var I,Col:Integer;
    D:TQueryDimension;
begin
  result:=False;
  AIndex:=-1;
  if (Query=nil) or (ADimension=nil) or (ARow<0) or (ARow>=Data.Count) then
     Exit;

  if (Query.Dimensions.Count=1) or ((Level=0) and (FSeriesField<>nil)) then
  begin
    D:=Query.Dimensions[0];
    if D.DatePart<>TDateTimePart.None then
    begin
      AIndex:=0;
      result:=D.Enabled and (D.Data=ADimension) and (ADimension.Kind=dkDateTime) and
              ((ANext=nil) or (ANext=ADimension)) and
              (D.Style<>TDimensionStyle.Column) and not D.Histogram.Active and
              (Query.Style=TQueryStyle.Summary) and
              (FinerPart(D.DatePart)<>TDateTimePart.None) and
              ((D.DatePart=TDateTimePart.Year) or (FLevels[Level].CalendarYear>0)) and
              (Data.Items.Count>0) and (Data.Items[0].Kind=dkInt32) and
              not Data.Items[0].Missing[ARow];
      Exit;
    end;
  end;

  // Only flat results have all the keys needed to identify an intersection.
  Col:=0;
  for I:=0 to Query.Dimensions.Count-1 do
  begin
    D:=Query.Dimensions[I];
    if not D.Enabled then
       Continue;

    if (D.Data=nil) or (D.Data=ANext) or (D.Data.Kind=dkUnknown) or
       ((D.Expression<>nil) and not (D.Expression is TDataItemExpression)) or
       (D.Style=TDimensionStyle.Column) or (D.DatePart<>TDateTimePart.None) or
       D.Histogram.Active or (Col>=Data.Items.Count) or
       (Data.Items[Col].Kind<>D.Data.Kind) or
       ((Query.Style=TQueryStyle.Summary) and (Data.Items[Col].Master<>D.Data)) then
       Exit;

    if D.Data=ADimension then
    begin
      if AIndex>=0 then
         Exit;
      AIndex:=I;
    end;
    Inc(Col);
  end;
  result:=AIndex>=0;
end;

function TBIDrill.CanDown(const ADimension:TDataItem; const ARow:TInteger):Boolean;
begin
  if Query=nil then
     result:=(ADimension<>nil) and (ARow>=0) and (ARow<Data.Count) and
             ((ADimension.Parent=Data) or (ADimension.Parent=FLevels[Level].Source))
  else
     result:=Length(Candidates(ADimension,ARow))>0;
end;

function Restriction(const ASource,AValues:TDataItem; const ARow:TInteger):TLogicalExpression;
var V:TExpression;
begin
  if AValues.Missing[ARow] then
     Exit(TLogicalExpression.Create(TIsNullData.Create(TDataItemExpression.Create(ASource)),
          TLogicalOperand.Equal,TBooleanExpression.Create(True)));

  case AValues.Kind of
    dkInt32: V:=TIntegerExpression.Create(AValues.Int32Data[ARow]);
    dkInt64: V:=TIntegerExpression.Create(AValues.Int64Data[ARow]);
   dkSingle: V:=TFloatExpression.Create(AValues.SingleData[ARow]);
   dkDouble: V:=TFloatExpression.Create(AValues.DoubleData[ARow]);
 dkExtended: V:=TFloatExpression.Create(AValues.ExtendedData[ARow]);
     dkText: V:=TTextExpression.Create(AValues.TextData[ARow]);
 dkDateTime: V:=TDateTimeExpression.Create(AValues.DateTimeData[ARow]);
  dkBoolean: V:=TBooleanExpression.Create(AValues.BooleanData[ARow]);
  else
    raise EArgumentException.Create('Unsupported drill dimension');
  end;

  result:=TLogicalExpression.Create(TDataItemExpression.Create(ASource),TLogicalOperand.Equal,V);
end;

function PeriodFilter(Field:TDataItem; Part:TDateTimePart; Year,Value:Integer):TExpression;
var First,Limit:TDateTime;
    Months:Integer;
begin
  case Part of
    TDateTimePart.Year: Months:=12;
    TDateTimePart.Quarter: Months:=3;
  else
    Months:=1;
  end;
  if Part=TDateTimePart.Year then First:=EncodeDate(Value,1,1)
  else First:=EncodeDate(Year,1+(Value-1)*Months,1);
  Limit:=IncMonth(First,Months);
  result:=TLogicalExpression.Create(
    TLogicalExpression.Create(TDataItemExpression.Create(Field),
      TLogicalOperand.GreaterOrEqual,TDateTimeExpression.Create(First)),
    TLogicalOperand.&And,
    TLogicalExpression.Create(TDataItemExpression.Create(Field),
      TLogicalOperand.Lower,TDateTimeExpression.Create(Limit)));
end;

// Keep the series dimension when drilling a calendar pivot. The deepest
// period defines the complete half-open range, including its parent year.
class procedure TBIDrill.ApplyCalendarPath(const Q:TBIQuery; const Path:array of Integer);
var Part:TDateTimePart;
    Selected,Key:TExpression;
begin
  if Length(Path)=0 then Exit;
  if (Length(Path)>3) or (Q.Dimensions.Count=0) or
     (Q.Dimensions[0].DatePart<>TDateTimePart.Year) or
     (Path[0]<1) or (Path[0]>9998) then
    raise EArgumentException.Create('Invalid calendar path');

  Part:=TDateTimePart.Year;
  if Length(Path)>1 then
  begin
    if (Path[1]<1) or (Path[1]>4) then
      raise EArgumentException.Create('Invalid quarter');
    Part:=FinerPart(Part);
  end;
  if Length(Path)>2 then
  begin
    if (Path[2]<1) or (Path[2]>12) or ((Path[2]-1) div 3+1<>Path[1]) then
      raise EArgumentException.Create('Invalid month');
    Part:=FinerPart(Part);
  end;

  Selected:=Q.Filter.Filter;
  try
    Key:=PeriodFilter(Q.Dimensions[0].Data,Part,Path[0],Path[High(Path)]);
    if Selected=nil then Selected:=Key
    else Selected:=TLogicalExpression.Create(Selected,TLogicalOperand.&And,Key);
    Q.Filter.Clear;
    Q.Filter.Enabled:=True;
    TFilterAccess(Q.Filter).ICustom:=Selected;
    Selected:=nil;
    Q.Dimensions[0].DatePart:=FinerPart(Part);
    Q.RemoveMissing.Rows:=True;
    Q.RemoveMissing.Columns:=True;
  finally
    Selected.Free;
  end;
end;

function TBIDrill.NextQuery(const ADimension:TDataItem; const ARow:TInteger;
                            const ANext:TDataItem):TBIQuery;
var Q:TBIQuery;
    Selected,Key:TExpression;
    Index,I,Col:Integer;
begin
  if (ANext=nil) or not ResolveRow(ADimension,ANext,ARow,Index) or
     (ANext.Kind=dkUnknown) or ((ANext.Parent<>ADimension.Parent) and
     not DimensionTables(ADimension).Exists(ANext.Parent)) then
     Exit(nil);

  Q:=TBIQuery.Create(nil);
  try
    Q.Assign(Query);
    Q.StartRow:=0;
    if ANext=ADimension then
       Q.Dimensions[Index].DatePart:=FinerPart(Query.Dimensions[Index].DatePart)
    else
       Q.Dimensions[Index].Data:=ANext;
    for I:=0 to Q.SortBy.Count-1 do
        if Q.SortBy[I].Data=ADimension then
           Q.SortBy[I].Data:=ANext;

    // Filter returns only enabled predicates, including the custom expression.
    Selected:=Q.Filter.Filter;
    try
      Col:=0;
      for I:=0 to Query.Dimensions.Count-1 do
          if Query.Dimensions[I].Enabled then
          begin
            if Query.Dimensions[I].DatePart=TDateTimePart.None then
               Key:=Restriction(Query.Dimensions[I].Data,Data.Items[Col],ARow)
            else
            begin
              Key:=PeriodFilter(ADimension,Query.Dimensions[I].DatePart,FLevels[Level].CalendarYear,
                                Data.Items[Col].Int32Data[ARow]);
            end;
            if Selected=nil then
               Selected:=Key
            else
               Selected:=TLogicalExpression.Create(Selected,TLogicalOperand.&And,Key);
            Inc(Col);
          end;

      // Both coordinates are now predicates. Do not group the detail by
      // the selected series again. Ordinary multi-axis queries retain their axes.
      if (Level=0) and (FSeriesField<>nil) then Q.Dimensions[1].Free;
      Q.Filter.Clear;
      Q.Filter.Enabled:=True;
      TFilterAccess(Q.Filter).ICustom:=Selected;
      Selected:=nil;
    finally
      Selected.Free;
    end;

    result:=Q;
  except
    Q.Free;
    raise;
  end;
end;

function TBIDrill.Preview(const ADimension:TDataItem; const ARow:TInteger;
                          const ANext:TDataItem):TDataItem;
var Q:TBIQuery;
begin
  Q:=NextQuery(ADimension,ARow,ANext);
  if Q=nil then Exit(nil);
  try
    result:=Q.Calculate;
  finally
    Q.Free;
  end;
end;

function TBIDrill.Down(const ADimension:TDataItem; const ARow:TInteger;
                       const ANext:TDataItem):Boolean;
var Q:TBIQuery;
    Choices:TDataArray;
    Year:Integer;
begin
  if Query=nil then
     Exit(Down([ADimension],ARow,ANext));
  if ANext=nil then
  begin
    Choices:=Candidates(ADimension,ARow);
    if Length(Choices)<>1 then Exit(False);
    Q:=NextQuery(ADimension,ARow,Choices[0]);
  end
  else
    Q:=NextQuery(ADimension,ARow,ANext);
  result:=Q<>nil;
  if result then
  try
    Year:=FLevels[Level].CalendarYear;
    if Query.Dimensions[0].DatePart=TDateTimePart.Year then
       Year:=Data.Items[0].Int32Data[ARow];
    Push(Q);
    FLevels[Level].CalendarYear:=Year;
    FLevels[Level].ParentRow:=ARow;
  except
    Q.Free;
    raise;
  end;
end;

end.

