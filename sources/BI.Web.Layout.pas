unit BI.Web.Layout;

interface

uses BI.DataItem, BI.Summary;

type
  TBIWebLayout=record
    // Empty result means the caller should use the JSON import instead.
    class function PreviewURL(const Layout:string;
      const Page:string='https://berneda.com/layout.php'):string; static;
    // Folder identifies the BIWeb table, including any |subtable suffix.
    class function Dashboard(const Folder,UserID:string; const Groups:TDataArray;
      const Measure:TDataItem; const Operation:TAggregate):string; static;
  end;

implementation

uses System.SysUtils, System.JSON, System.NetEncoding;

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

class function TBIWebLayout.Dashboard(const Folder,UserID:string;
  const Groups:TDataArray; const Measure:TDataItem; const Operation:TAggregate):string;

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
    result.AddPair('path',TJSONArray.Create.Add(Field.Parent.Name).Add(Field.Name));
    result.AddPair('kind',Field.Kind.ToString);
  end;

  function Parameter(const Field:TDataItem; IsMeasure:Boolean):string;
  var Item:TJSONObject;
  begin
    Item:=FieldInfo(Field,True);
    try
      if IsMeasure then Item.AddPair('operation',LowerCase(Operation.ToString))
      else Item.AddPair('direccio','vertical');
      result:=TNetEncoding.URL.Encode('['+Item.ToJSON+']');
    finally
      Item.Free;
    end;
  end;

var Root,Controls,Views,Node,Info:TJSONObject;
    I,N:Integer;
    URL:string;
    Field:TDataItem;
begin
  if (Trim(Folder)='') or (Length(Groups)=0) or (Measure=nil) or
     (Measure.Parent=nil) or Measure.AsTable then
     raise EArgumentException.Create('A BIWeb folder, groups and one measure are required');
  for Field in Groups do
      if (Field=nil) or (Field.Parent<>Measure.Parent) or Field.AsTable then
         raise EArgumentException.Create('BIWeb layout requires fields from one table');

  URL:='/bi/?folder='+TNetEncoding.URL.Encode(Folder);
  if UserID<>'' then URL:=URL+'&user_id='+TNetEncoding.URL.Encode(UserID);
  N:=High(Groups);
  URL:=URL+'&rows='+Parameter(Groups[N],False)+'&measures='+Parameter(Measure,True);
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
    Zone('chart','vertical',60,Views).AddPair('url',URL+'&format=.png');
    Zone('table','vertical',40,Views).AddPair('url',URL+'&format=table');
    result:=Root.Format(2);
  finally
    Root.Free;
  end;
end;

end.
