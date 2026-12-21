unit BI.Web.Dimensions;

interface

uses System.Classes, BI.DataItem, BI.DataSource, BI.Drill, BI.Query,
     BI.Web.Context, BI.Arrays;

type
  // The query and its calculated tables belong to this request only.
  TDimensionCursor=class(TDataCursor)
  private
    FDrill:TBIDrill;
    FCandidates:TArray<TDataArray>;
    FResolved:TArray<Boolean>;
    FBase,FPath,FTrail,FUpURL,FParentLabel:String;
    FPreferred:Integer;
    function PreferredChild:Integer;
    function CurrentURL:String;
    function Choices(const Axis:Integer; const Row:TInteger):TDataArray;
    function NextURL(const Step:String):String;
    function Replay(const Path:String):Boolean;
    function Menu(const Row:TInteger):String;
  public
    destructor Destroy; override;
    class function Supports(const Q:TBIQuery; const Params:TStrings):Boolean; static;
    function PrepareDrill(const Q:TBIQuery; const Params:TStrings;
                          const Context:TWebContext):Boolean;
    function Link(const Row:TInteger):String;
    property Trail:String read FTrail;
    property UpURL:String read FUpURL;
    procedure AddUpButton(const Lines:TStrings);
  end;

implementation

uses System.SysUtils, System.NetEncoding, System.JSON, BI.Expression;

const MaxDepth=12;

class function TDimensionCursor.Supports(const Q:TBIQuery; const Params:TStrings):Boolean;
var I:Integer;
begin
  result:=False;
  if (Params.Values['folder']='') or (Q.Measures.Count=0) or
     (Q.Dimensions.Count=0) then Exit;

  for I:=0 to Q.Dimensions.Count-1 do
    if (Q.Dimensions[I].Data=nil) or Q.Dimensions[I].Histogram.Active or
       (Q.Dimensions[I].RealStyle=TDimensionStyle.Column) then Exit;
  result:=True;
end;

destructor TDimensionCursor.Destroy;
begin
  Data:=nil;
  FDrill.Free;
  inherited;
end;

function TDimensionCursor.Choices(const Axis:Integer; const Row:TInteger):TDataArray;
begin
  if (Axis<0) or (Axis>=FDrill.Query.Dimensions.Count) or
     (Row<0) or (Row>=FDrill.Data.Count) or (FDrill.Level>=MaxDepth) then Exit(nil);
  // The field list is common to the visible bars. During replay the query
  // changes on every step, so always ask TBIDrill again.
  if (Length(FResolved)=0) or
     (FDrill.Query.Dimensions[Axis].DatePart<>TDateTimePart.None) then
    Exit(FDrill.Candidates(FDrill.Query.Dimensions[Axis].Data,Row));
  if not FResolved[Axis] then
  begin
    FCandidates[Axis]:=FDrill.Candidates(FDrill.Query.Dimensions[Axis].Data,Row);
    FResolved[Axis]:=True;
  end;
  result:=FCandidates[Axis];
end;

function TDimensionCursor.CurrentURL:String;
begin
  result:=FBase;
  if FPath<>'' then result:=result+'&dimpath='+FPath;
end;

function TDimensionCursor.PreferredChild:Integer;
var Fields:TDataArray;
    Dimension,Child,Table,Key,Fact:TDataItem;
    I:Integer;
begin
  result:=-1;
  if (FDrill.Query.Dimensions.Count<>1) or (Data.Count=0) then Exit;
  Fields:=Choices(0,0);
  if Length(Fields)<2 then Exit;
  Dimension:=FDrill.Query.Dimensions[0].Data.Parent;
  Fact:=FDrill.Query.Measures[0].RealData;
  if Fact=nil then Exit;
  if not Fact.AsTable then Fact:=Fact.Parent;

  // Follow one unambiguous child on the route to the fact table.
  // Use its first descriptive text field, as in the master/detail chart.
  Child:=nil;
  for I:=0 to High(Fields) do
  begin
    Table:=Fields[I].Parent;
    if (Table=nil) or (Table=Dimension) or (Table=Fact) or (Table=Child) then Continue;
    for Key in Table.Items.AsArray do
      if (Key.Master<>nil) and (Key.Master.Parent=Dimension) then
      begin
        if Child<>nil then Exit(-1);
        Child:=Table;
        Break;
      end;
  end;
  if Child<>nil then
    for I:=0 to High(Fields) do
      if (Fields[I].Parent=Child) and (Fields[I].Kind=dkText) then Exit(I);
end;

procedure TDimensionCursor.AddUpButton(const Lines:TStrings);
var I:Integer;
begin
  if FUpURL='' then Exit;
  I:=Lines.IndexOf('</svg>');
  if I<0 then Exit;
  Lines.Insert(I,'<a id="drill-up" xlink:href="'+TNetEncoding.HTML.Encode(FUpURL)+
    '" style="cursor:pointer"><title>&#8593; '+TNetEncoding.HTML.Encode(FParentLabel)+
    '</title><rect x="6" y="6" width="36" height="36" rx="8" fill="#2463a6"/>'+
    '<path d="M24 33V15 M16 23L24 15L32 23" stroke="white" stroke-width="2.5" '+
    'stroke-linecap="round" stroke-linejoin="round" fill="none"/></a>');
end;

function TDimensionCursor.NextURL(const Step:String):String;
begin
  result:=FBase+'&dimpath=';
  if FPath<>'' then result:=result+FPath+',';
  result:=result+Step;
end;

function TDimensionCursor.Replay(const Path:String):Boolean;
var Step:String;
    Parts:TArray<String>;
    Axis,Target:Integer;
    Row:TInteger;
    Fields:TDataArray;
begin
  result:=False;
  if Length(Path)>512 then Exit;
  if Path<>'' then
    for Step in Path.Split([',']) do
    begin
      Parts:=Step.Split(['.']);
      if Length(Parts)<>3 then Exit;
      Axis:=StrToIntDef(Parts[0],-1);
      Row:=StrToIntDef(Parts[1],-1);
      Target:=StrToIntDef(Parts[2],-1);
      Fields:=Choices(Axis,Row);
      if (Target<0) or (Target>=Length(Fields)) then Exit;
      FUpURL:=CurrentURL;
      FParentLabel:=FDrill.Data.Items[Axis].Name;
      if FTrail<>'' then FTrail:=FTrail+' / ';
      FTrail:=FTrail+FDrill.Data.Items[Axis].DataToString(Row);
      FDrill.Query.RemoveMissing.Rows:=True;
      if not FDrill.Down(FDrill.Query.Dimensions[Axis].Data,Row,Fields[Target]) then Exit;
      if FPath<>'' then FPath:=FPath+',';
      FPath:=FPath+IntToStr(Axis)+'.'+IntToStr(Row)+'.'+IntToStr(Target);
    end;
  result:=True;
end;

function TDimensionCursor.Link(const Row:TInteger):String;
var I:Integer;
    Fields:TDataArray;
begin
  result:='';
  for I:=0 to FDrill.Query.Dimensions.Count-1 do
  begin
    Fields:=Choices(I,Row);
    if Length(Fields)=0 then Continue;
    if FPreferred>=0 then
      Exit(NextURL('0.'+IntToStr(Row)+'.'+IntToStr(FPreferred)));
    if (Length(Fields)>1) or (result<>'') then
      Exit(CurrentURL+'&dimpick='+IntToStr(Row));
    result:=NextURL(IntToStr(I)+'.'+IntToStr(Row)+'.0');
  end;
end;

function TDimensionCursor.Menu(const Row:TInteger):String;
var I,J:Integer;
    Fields:TDataArray;
    URL,Caption:String;
    HTML:TStringBuilder;
begin
  HTML:=TStringBuilder.Create;
  try
    for I:=0 to FDrill.Query.Dimensions.Count-1 do
    begin
      Fields:=Choices(I,Row);
      if Length(Fields)=0 then Continue;
      Caption:=FDrill.Data.Items[I].Name+' / '+FDrill.Data.Items[I].DataToString(Row);
      HTML.Append('<h3><a id="drill-up-'+IntToStr(I)+'" href="'+TNetEncoding.HTML.Encode(CurrentURL)+
                  '">&#8593;</a> '+TNetEncoding.HTML.Encode(Caption)+'</h3>');
      for J:=0 to High(Fields) do
      begin
        URL:=NextURL(IntToStr(I)+'.'+IntToStr(Row)+'.'+IntToStr(J));
        if (J=0) or (Fields[J-1].Parent<>Fields[J].Parent) then
        begin
          if J>0 then HTML.Append('</ul></details>');
          HTML.Append('<details><summary>'+TNetEncoding.HTML.Encode(Fields[J].Parent.Name)+'</summary><ul>');
        end;
        HTML.Append('<li><a href="'+TNetEncoding.HTML.Encode(URL)+'">'+
                    TNetEncoding.HTML.Encode(Fields[J].Name)+'</a></li>');
      end;
      HTML.Append('</ul></details>');
    end;
    if HTML.Length>0 then
      result:='<div style="max-height:70vh;overflow:auto">'+HTML.ToString+'</div>';
  finally
    HTML.Free;
  end;
end;

function TDimensionCursor.PrepareDrill(const Q:TBIQuery; const Params:TStrings;
                                       const Context:TWebContext):Boolean;
var Key,Pick,Body,Value:String;
    Filters,Item:TJSONValue;

  procedure IncludeParam(const Name:String);
  begin
    if Params.Values[Name]<>'' then
      FBase:=FBase+'&'+TNetEncoding.URL.Encode(Name)+'='+TNetEncoding.URL.Encode(Params.Values[Name]);
  end;

begin
  FBase:='?folder='+TNetEncoding.URL.Encode(Params.Values['folder']);
  for Key in TArray<String>.Create('user_id','node','rows','measures','order','filters',
                                  'series','orientation','direction','theme','others') do
    IncludeParam(Key);

  // Carry only parameters referenced by saved layout filters.
  if Params.Values['filters']<>'' then
  begin
    Filters:=TJSONObject.ParseJSONValue(Params.Values['filters']);
    try
      if Filters is TJSONArray then
        for Item in TJSONArray(Filters) do
          if Item.TryGetValue<String>('operand',Value) and Value.StartsWith('@') then
            IncludeParam(Copy(Value,2,MaxInt));
    finally
      Filters.Free;
    end;
  end;

  FDrill:=TBIDrill.Create(Q);
  Pick:=Params.Values['dimpick'];
  result:=False;
  if Replay(Params.Values['dimpath']) then
  begin
    if Pick='' then
    begin
      SetLength(FCandidates,FDrill.Query.Dimensions.Count);
      SetLength(FResolved,Length(FCandidates));
      Data:=FDrill.Data;
      FPreferred:=PreferredChild;
      Exit(True);
    end;
    Body:=Menu(StrToIntDef(Pick,-1));
  end;
  Context.ContentType:='text/html; charset=utf-8';
  if Body='' then Body:='<a href="'+TNetEncoding.HTML.Encode(FBase)+'">&#8592;</a>';
  Context.ContentText:=Body;
end;

end.
