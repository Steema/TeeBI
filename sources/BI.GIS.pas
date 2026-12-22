unit BI.GIS;

interface

{$IF CompilerVersion>=27}

uses
  System.Classes, BI.JSON.Standard, BI.Arrays, BI.DataItem, BI.DataSource;

type
  EGeoJSON=class(EBIException);

  // One row per feature. Geometry is a complete GeoJSON geometry, never
  // a chart object. Point coordinates follow TeeGeoJSON's X/Y convention.
  TBIGeoJSON=class(TBITextSource)
  public
    class function FileFilter:TFileFilters; override;
    class function Supports(const Extension:String):Boolean; override;
    class function ImportObject(const Root:TJSONObject):TDataItem; static;
    class function ImportText(const Text:String):TDataItem; static;
    class procedure RemoveEmptyMetadata(const Data:TDataItem); static;
    function Import(const Strings:TStrings):TDataArray; overload; override;
  end;
{$ENDIF}

implementation

{$IF CompilerVersion>=27}

uses
  System.SysUtils, System.Generics.Collections;

type
  TField=class
    Name : String;
    Known : Boolean;
    Kind : TDataKind;
    Column : TDataItem;
    procedure Observe(const Value:TJSONValue);
    procedure Put(const Row:Integer; const Value:TJSONValue);
  end;

procedure TField.Observe(const Value:TJSONValue);
var K : TDataKind;
    N : Int64;
begin
  if (Value=nil) or (Value is TJSONNull) then Exit;

  if Value is TJSONNumber then
  begin
    if TryStrToInt64(Value.Value,N) then
       K:=dkInt64
    else if (Pos('.',Value.Value)>0) or (Pos('e',LowerCase(Value.Value))>0) then
       K:=dkDouble
    else
       K:=dkText; // integer outside the Int64 range
  end
  else if TStandardJSON.IsBooleanValue(Value) then
     K:=dkBoolean
  else
     K:=dkText;

  if not Known then
     Kind:=K
  else if K<>Kind then
    if (K in [dkInt64,dkDouble]) and (Kind in [dkInt64,dkDouble]) then
       Kind:=dkDouble
    else
       Kind:=dkText;

  Known:=True;
end;

procedure TField.Put(const Row:Integer; const Value:TJSONValue);
begin
  if (Value=nil) or (Value is TJSONNull) then Exit;
  Column.Missing[Row]:=False;
  case Kind of
    dkInt64: Column.Int64Data[Row]:=StrToInt64(Value.Value);
    dkDouble: Column.DoubleData[Row]:=TJSONNumber(Value).AsDouble;
    dkBoolean: Column.BooleanData[Row]:=Value.Value='true';
    dkText:
      if Value is TJSONString then
         Column.TextData[Row]:=Value.Value
      else
         Column.TextData[Row]:=TStandardJSON.Serialize(Value);
  end;
end;

function ObjectOf(const Value:TJSONValue):TJSONObject;
begin
  if not (Value is TJSONObject) then
     raise EGeoJSON.Create('Expected a GeoJSON object');
  result:=TJSONObject(Value);
end;

function ArrayOfValues(const Value:TJSONValue):TJSONArray;
begin
  if not (Value is TJSONArray) then
     raise EGeoJSON.Create('Expected a GeoJSON array');
  result:=TJSONArray(Value);
end;

function TypeOfObject(const Obj:TJSONObject):String;
var V : TJSONValue;
begin
  V:=TStandardJSON.Member(Obj,'type');
  if not (V is TJSONString) then
     raise EGeoJSON.Create('Missing GeoJSON type');
  result:=V.Value;
end;

procedure CheckCoordinates(const A:TJSONArray; Depth:Integer; Polygon:Boolean);
var I : Integer;
    First,Last : TJSONArray;
begin
  if Depth=0 then
  begin
    if A.Count<2 then
       raise EGeoJSON.Create('Expected longitude and latitude');
    for I:=0 to A.Count-1 do
        if not (A.Items[I] is TJSONNumber) then
           raise EGeoJSON.Create('Expected numeric coordinates');
  end
  else
  begin
    if (A.Count=0) or ((Depth=1) and not Polygon and (A.Count<2)) then
       raise EGeoJSON.Create('Incomplete GeoJSON coordinates');
    for I:=0 to A.Count-1 do
        CheckCoordinates(ArrayOfValues(A.Items[I]),Depth-1,Polygon);

    if Polygon and (Depth=1) then
    begin
      First:=TJSONArray(A.Items[0]);
      Last:=TJSONArray(A.Items[A.Count-1]);
      if (A.Count<4) or (First.Count<>Last.Count) then
         raise EGeoJSON.Create('Invalid GeoJSON polygon ring');
      for I:=0 to First.Count-1 do
          if TJSONNumber(First.Items[I]).AsDouble<>TJSONNumber(Last.Items[I]).AsDouble then
             raise EGeoJSON.Create('Unclosed GeoJSON polygon ring');
    end;
  end;
end;

procedure CheckGeometry(const Obj:TJSONObject);
var K : String;
    A : TJSONArray;
    I : Integer;
begin
  K:=TypeOfObject(Obj);
  if K='GeometryCollection' then
  begin
    A:=ArrayOfValues(TStandardJSON.Member(Obj,'geometries'));
    for I:=0 to A.Count-1 do
        CheckGeometry(ObjectOf(A.Items[I]));
    Exit;
  end;

  A:=ArrayOfValues(TStandardJSON.Member(Obj,'coordinates'));
  if K='Point' then CheckCoordinates(A,0,False)
  else if K='MultiPoint' then
  begin
    for I:=0 to A.Count-1 do
        CheckCoordinates(ArrayOfValues(A.Items[I]),0,False);
  end
  else if K='LineString' then CheckCoordinates(A,1,False)
  else if K='MultiLineString' then CheckCoordinates(A,2,False)
  else if K='Polygon' then CheckCoordinates(A,2,True)
  else if K='MultiPolygon' then CheckCoordinates(A,3,True)
  else raise EGeoJSON.CreateFmt('Unknown geometry: %s',[K]);
end;

// Only the generated fields are optional. Keep the source schema intact.
class procedure TBIGeoJSON.RemoveEmptyMetadata(const Data:TDataItem);
var I:Integer;
    Field:TDataItem;
begin
  if Data.Kind<>dkUnknown then Exit;
  if Data.Count=0 then
  begin
    for I:=0 to Data.Items.Count-1 do
        RemoveEmptyMetadata(Data.Items[I]);
    Exit;
  end;
  if (Data.Items.Find('Geometry')=nil) or (Data.Items.Find('GeometryType')=nil) then Exit;
  for I:=Data.Items.Count-1 downto 0 do
  begin
    Field:=Data.Items[I];
    if ((Field.Name='Longitude') or (Field.Name='Latitude') or
        (Field.Name='FeatureID') or (Field.Name='CRS')) and
       (Field.Missing.MissingCount=Data.Count) then
    begin
      Data.Items.Delete(Field);
      Field.Free;
    end;
  end;
end;

class function TBIGeoJSON.ImportObject(const Root:TJSONObject):TDataItem;
var Features : TJSONArray;
    Fields : TObjectList<TField>;
    Lookup : TDictionary<String,TField>;
    Names : TStringList;
    Count : Integer;
    Geometry,GeometryType,FeatureID,Longitude,Latitude,CRS : TField;

  function NewField(const Name:String; Kind:TDataKind):TField;
  begin
    result:=TField.Create;
    Fields.Add(result);
    result.Name:=Name;
    result.Kind:=Kind;
    Names.Add(Name);
  end;

  function PropertyField(const Key:String):TField;
  var Name : String;
  begin
    if not Lookup.TryGetValue(Key,result) then
    begin
      Name:=Key;
      if Name='' then Name:='Property';
      while Names.IndexOf(Name)>=0 do
         Name:='Property_'+Name;
      result:=NewField(Name,dkText);
      Lookup.Add(Key,result);
    end;
  end;

  procedure ReadRow(Row:Integer; WriteData:Boolean);
  var Obj,G : TJSONObject;
      V,P,ID : TJSONValue;
      Pair : TJSONPair;
      A : TJSONArray;
      F : TField;
      K : String;
  begin
    if Features=nil then Obj:=Root
    else Obj:=ObjectOf(Features.Items[Row]);

    if TypeOfObject(Obj)='Feature' then
    begin
      ID:=TStandardJSON.Member(Obj,'id');
      if WriteData then FeatureID.Put(Row,ID)
      else FeatureID.Observe(ID);

      P:=TStandardJSON.Member(Obj,'properties');
      if not (P is TJSONNull) and (P<>nil) then
         for Pair in ObjectOf(P) do
         begin
           F:=PropertyField(Pair.JsonString.Value);
           if WriteData then F.Put(Row,Pair.JsonValue)
           else F.Observe(Pair.JsonValue);
         end;
      V:=TStandardJSON.Member(Obj,'geometry');
    end
    else if Features<>nil then
       raise EGeoJSON.Create('Expected a Feature')
    else V:=Obj;

    if WriteData then
      if TStandardJSON.Member(Obj,'crs')<>nil then CRS.Put(Row,TStandardJSON.Member(Obj,'crs'))
      else CRS.Put(Row,TStandardJSON.Member(Root,'crs'));
    if V is TJSONNull then Exit;
    G:=ObjectOf(V);
    if not WriteData then
       CheckGeometry(G)
    else
    begin
      Geometry.Put(Row,G);
      GeometryType.Put(Row,TStandardJSON.Member(G,'type'));
      K:=TypeOfObject(G);
      if K='Point' then
      begin
        A:=ArrayOfValues(TStandardJSON.Member(G,'coordinates'));
        Longitude.Put(Row,A.Items[0]);
        Latitude.Put(Row,A.Items[1]);
      end;
    end;
  end;

var I : Integer;
    F : TField;
begin
  Features:=nil;
  Count:=1;
  if TypeOfObject(Root)='FeatureCollection' then
  begin
    Features:=ArrayOfValues(TStandardJSON.Member(Root,'features'));
    Count:=Features.Count;
  end;

  Fields:=TObjectList<TField>.Create;
  Lookup:=TDictionary<String,TField>.Create;
  Names:=TStringList.Create;
  try
    Names.Sorted:=True;
    Geometry:=NewField('Geometry',dkText);
    GeometryType:=NewField('GeometryType',dkText);
    FeatureID:=NewField('FeatureID',dkText);
    Longitude:=NewField('Longitude',dkDouble);
    Latitude:=NewField('Latitude',dkDouble);
    CRS:=NewField('CRS',dkText);
    for I:=0 to Count-1 do ReadRow(I,False);

    result:=TDataItem.Create(True);
    try
      for F in Fields do F.Column:=result.Items.Add(F.Name,F.Kind);
      result.Resize(Count);
      for F in Fields do
          for I:=0 to Count-1 do F.Column.Missing[I]:=True;
      for I:=0 to Count-1 do ReadRow(I,True);
      RemoveEmptyMetadata(result);
    except
      result.Free;
      raise;
    end;
  finally
    Names.Free;
    Lookup.Free;
    Fields.Free;
  end;
end;

class function TBIGeoJSON.ImportText(const Text:String):TDataItem;
var Root : TJSONValue;
begin
  Root:=TJSONObject.ParseJSONValue(Text);
  try
    result:=ImportObject(ObjectOf(Root));
  finally
    Root.Free;
  end;
end;

function TBIGeoJSON.Import(const Strings:TStrings):TDataArray;
begin
  SetLength(result,1);
  result[0]:=ImportText(Strings.Text);
end;

class function TBIGeoJSON.FileFilter:TFileFilters;
begin
  result:=nil;
  result.Add('GeoJSON files','*.geojson');
end;

class function TBIGeoJSON.Supports(const Extension:String):Boolean;
begin
  result:=SameText(Extension,'.geojson');
end;

initialization
  TBIFileImporters.RegisterClass(TBIGeoJSON);
finalization
  TBIFileImporters.UnRegisterClass(TBIGeoJSON);
{$ENDIF}

end.
