unit BI.Web.Drill;

interface

uses System.Classes, BI.DataItem, BI.Drill, BI.Arrays, BI.Web.Context;

type
  // One instance per request. Never retain a table or a drill history across requests.
  TWebDrill=class(TBIDrill)
  private
    class function NodeURL(const Params:TStrings):String; static;
  public
    class function Open(const Source:TDataItem; const Params:TStrings):TWebDrill; static;
    class function RowURL(const Params:TStrings):String; static;
    class function Respond(const Source:TDataItem; const Params:TStrings;
                           const Context:TWebContext):Boolean; static;
    function Counts(out Detail,Labels:TDataItem; out Values:TNativeIntArray):Boolean;
  end;

implementation

uses System.SysUtils, System.NetEncoding, BI.DataSource;

class function TWebDrill.Open(const Source:TDataItem; const Params:TStrings):TWebDrill;
var Table,Field:TDataItem;
    Tables:TDataArray;
begin
  result:=nil;
  if (Source=nil) or not Source.AsTable or (Source.Parent=nil) or Source.Parent.AsTable or
     (Params.Values['folder']='') or (Params.Values['summary']<>'') or
     (Params.Values['query']<>'') or (Params.Values['sql']<>'') or
     (Params.Values['rows']<>'') or (Params.Values['measures']<>'') or
     (Params.Values['info']<>'') then Exit;

  // Only siblings with a declared foreign key. Never infer joins from names.
  for Table in Source.Parent.Items.AsArray do
    if Table.AsTable and (Table<>Source) then
      for Field in Table.Items.AsArray do
        if (Field.Master<>nil) and (Field.Master.Parent=Source) then
        begin
          Tables.Add(Table);
          Break;
        end;

  if Tables<>nil then result:=TWebDrill.Create(Source,Tables);
end;

class function TWebDrill.NodeURL(const Params:TStrings):String;
var Key:String;
begin
  result:='?folder='+TNetEncoding.URL.Encode(Params.Values['folder']);
  for Key in TArray<String>.Create('user_id','node') do
    if Params.Values[Key]<>'' then
      result:=result+'&'+Key+'='+TNetEncoding.URL.Encode(Params.Values[Key]);
end;

class function TWebDrill.RowURL(const Params:TStrings):String;
begin
  result:=NodeURL(Params)+'&drill='+TNetEncoding.URL.Encode(Params.Values['node'])+':';
end;

// A text histogram has no row identity. For a single direct relation with a
// unique master key, count the child rows in one pass instead of drilling N times.
function TWebDrill.Counts(out Detail,Labels:TDataItem; out Values:TNativeIntArray):Boolean;
var Choices:TDataArray;
    Field,Key:TDataItem;
    Groups:TArray<TCursorIndex>;
    Bin:TNativeInteger;
    I:TInteger;
begin
  result:=False;
  if Data.Count=0 then Exit;
  Choices:=Candidates(0);
  if Length(Choices)<>1 then Exit;
  Detail:=Choices[0];
  Key:=nil;
  for Field in Detail.Items.AsArray do
    if (Field.Master<>nil) and (Field.Master.Parent=Data) then
    begin
      if Key<>nil then Exit;
      Key:=Field;
    end;
  if Key=nil then Exit;
  Labels:=Key.Master;
  for Field in Data.Items.AsArray do
    if (Field.Kind=dkText) and (Field.Master=nil) then
    begin
      Labels:=Field;
      Break;
    end;
  Groups:=MasterGroups(Key,Key.Master,nil);
  if Length(Groups)<>Data.Count then Exit;
  SetLength(Values,Data.Count);
  for I:=0 to Data.Count-1 do
  begin
    if Key.Master.Missing[I] or not Key.Master.FindInMap(I,Bin) then Exit;
    Values[I]:=Length(Groups[Bin]);
  end;
  result:=True;
end;

class function TWebDrill.Respond(const Source:TDataItem; const Params:TStrings;
                                  const Context:TWebContext):Boolean;
const PageSize=100;
var Drill:TWebDrill;
    Token,Prefix,URL,Choice:String;
    Row,Offset,Stop,I:TInteger;
    Table,Field:TDataItem;
    Choices:TDataArray;
    HTML:TStringBuilder;

  function Escape(const S:String):String;
  begin
    result:=TNetEncoding.HTML.Encode(S);
  end;

  procedure Link(const Target,Caption:String);
  begin
    HTML.Append('<a href="'+Escape(Target)+'">'+Escape(Caption)+'</a> ');
  end;

begin
  Token:=Params.Values['drill'];
  Prefix:=Params.Values['node']+':';
  result:=(Token<>'') and Token.StartsWith(Prefix) and (Params.Values['tree']='');
  if not result then Exit;

  Context.ContentType:='text/html; charset=utf-8';
  Context.ContentText:='<p>Detail unavailable.</p>';
  Row:=StrToIntDef(Copy(Token,Length(Prefix)+1,MaxInt),-1);
  if (Source=nil) or (Row<0) then Exit;
  Drill:=Open(Source,Params);
  if Drill=nil then Exit;
  try
    Choices:=Drill.Candidates(Row);
    if Length(Choices)=0 then Exit;
    URL:=RowURL(Params)+IntToStr(Row);
    Choice:=Params.Values['detail'];
    HTML:=TStringBuilder.Create;
    try
      HTML.Append('<div style="overflow:auto;max-height:70vh">');
      Link(NodeURL(Params),#$2190+' '+Source.Name);
      if (Length(Choices)>1) and (Choice='') then
      begin
        for Table in Choices do
        begin
          HTML.Append('<p>');
          Link(URL+'&detail='+IntToStr(Source.Parent.Items.AsArray.IndexOf(Table)),Table.Name);
          HTML.Append('</p>');
        end;
      end
      else
      begin
        Table:=Choices[0];
        if Choice<>'' then
        begin
          I:=StrToIntDef(Choice,-1);
          if (I<0) or (I>=Source.Parent.Items.Count) then Exit;
          Table:=Source.Parent.Items[I];
          if not Choices.Exists(Table) then Exit;
          URL:=URL+'&detail='+IntToStr(I);
        end;
        if not Drill.Down(Row,Table) then Exit;
        Offset:=StrToIntDef(Params.Values['drillstart'],0);
        if (Offset<0) or (Offset>Drill.Data.Count) then Exit;
        Stop:=Offset+PageSize;
        if Stop>Drill.Data.Count then Stop:=Drill.Data.Count;
        HTML.Append('<table><caption>'+Escape(Table.Name)+' ('+IntToStr(Drill.Data.Count)+')</caption><thead><tr>');
        for Field in Drill.Data.Items.AsArray do
          HTML.Append('<th>'+Escape(Field.Name)+'</th>');
        HTML.Append('</tr></thead><tbody>');
        for I:=Offset to Stop-1 do
        begin
          HTML.Append('<tr>');
          for Field in Drill.Data.Items.AsArray do
            if Field.Missing[I] then HTML.Append('<td></td>')
            else HTML.Append('<td>'+Escape(Field.DataToString(I))+'</td>');
          HTML.Append('</tr>');
        end;
        HTML.Append('</tbody></table>');
        if Offset>=PageSize then Link(URL+'&drillstart='+IntToStr(Offset-PageSize),#$2190+'');
        if Stop<Drill.Data.Count then Link(URL+'&drillstart='+IntToStr(Stop),#$2192);
      end;
      Context.ContentText:=HTML.ToString+'</div>';
    finally
      HTML.Free;
    end;
  finally
    Drill.Free;
  end;
end;

end.
