unit BI.Web.Modules.GIS;

interface

uses BI.Web.Modules, BI.Web.Context;

type
  TGISModule=class(TModule)
  public
    function Get(const AContext:TWebContext):Boolean; override;
    function Post(const AContext:TWebContext):Boolean; override;
  end;

implementation

uses System.Classes, System.SysUtils, System.JSON,
     BI.DataItem, BI.Persist, BI.GIS.Repository, BI.Web.Logs;

const
  Services:array[TGISServiceKind] of String=('Auto','WFS','ArcGIS REST','OGC API Features');

function Repositories:TJSONObject;
var Extra:String;
    V:TJSONValue;
    P:TJSONPair;
begin
  result:=TJSONObject.Create;
  result.AddPair('ICGC '+#$B7+' Catalunya','https://geoserveis.icgc.cat/servei/catalunya/divisions-administratives/wfs');
  result.AddPair('Esri '+#$B7+' USA','https://sampleserver6.arcgisonline.com/arcgis/rest/services/USA/MapServer');
  result.AddPair('pygeoapi '+#$B7+' Demo','https://demo.pygeoapi.io/master/collections');
  Extra:=GetEnvironmentVariable('TEEBI_GIS_REPOSITORIES');
  if Extra='' then Exit;
  V:=TJSONObject.ParseJSONValue(Extra);
  try
    if V is TJSONObject then
      for P in TJSONObject(V) do
        if (P.JsonValue is TJSONString) and (result.GetValue(P.JsonString.Value)=nil) then
           result.AddPair(P.JsonString.Value,P.JsonValue.Value);
  finally
    V.Free;
  end;
end;

function PublicRepository(const URL:String):TGISRepository;
var Sources:TJSONObject;
    Pair:TJSONPair;
begin
  Sources:=Repositories;
  try
    for Pair in Sources do
        if Pair.JsonValue.Value=URL then Exit(TGISRepository.Create(URL));
    raise EGISRepository.Create('Unknown GIS repository');
  finally
    Sources.Free;
  end;
end;

function Key(const L:TGISLayer):String;
begin
  result:=L.URL+'#'+L.ID;
end;

function Catalog(Repo:TGISRepository):TJSONArray;
var L:TGISLayer;
    Info:TJSONObject;
begin
  result:=TJSONArray.Create;
  try
    for L in Repo.Layers do
    begin
      Info:=TJSONObject.Create;
      result.AddElement(Info);
      Info.AddPair('key',Key(L));
      Info.AddPair('id',L.ID);
      Info.AddPair('title',L.Title);
      Info.AddPair('description',L.Description);
      Info.AddPair('geometry',L.GeometryType);
      Info.AddPair('crs',L.CRS);
      Info.AddPair('service',Services[L.Service]);
    end;
  except
    result.Free;
    raise;
  end;
end;

procedure SaveSelection(Repo:TGISRepository; const Keys:String; Stream:TStream);
var V,Item:TJSONValue;
    Selected:TStringList;
    Data,Table:TDataItem;
    I:Integer;
    L:TGISLayer;
begin
  Selected:=TStringList.Create;
  try
    Selected.CaseSensitive:=True;
    V:=TJSONObject.ParseJSONValue(Keys);
    try
      if not (V is TJSONArray) or (TJSONArray(V).Count<1) or (TJSONArray(V).Count>20) then
         raise EGISRepository.Create('Select 1 to 20 layers');
      for Item in TJSONArray(V) do
      begin
        if not (Item is TJSONString) or (Selected.IndexOf(Item.Value)>=0) then
           raise EGISRepository.Create('Invalid layer key');
        Selected.Add(Item.Value);
      end;
    finally
      V.Free;
    end;

    Data:=TDataItem.Create(False);
    try
      for L in Repo.Layers do
      begin
        I:=Selected.IndexOf(Key(L));
        if I<0 then Continue;
        Selected.Delete(I);
        Table:=Repo.Import(L);
        Data.Items.Add(Table);
        if L.Title<>'' then Table.Name:=L.Title;
      end;
      if Selected.Count<>0 then raise EGISRepository.Create('Unknown GIS layer');
      if Data.Items.Count=1 then Table:=Data.Items[0]
      else Table:=Data;
      TDataItemPersistence.Save(Table,Stream);
    finally
      Data.Free;
    end;
  finally
    Selected.Free;
  end;
end;

procedure Failure(C:TWebContext; E:Exception);
begin
  TWebLogs.DebugMsg('GIS: '+E.ClassName+': '+E.Message);
  C.ContentType:='application/json; charset=utf-8';
  C.ContentText:='{"error":"GIS request failed"}';
end;

function TGISModule.Get(const AContext:TWebContext):Boolean;
var Action:String;
    Repo:TGISRepository;
    V:TJSONValue;
begin
  Action:=AContext.Params.Values['gis'];
  result:=Action<>'';
  if not result then Exit;
  try
    if Action='repositories' then V:=Repositories
    else if Action='layers' then
    begin
      Repo:=PublicRepository(AContext.Params.Values['source']);
      try
        V:=Catalog(Repo);
      finally
        Repo.Free;
      end;
    end
    else raise EGISRepository.Create('Unknown GIS request');
    try
      AContext.ContentType:='application/json; charset=utf-8';
      AContext.ContentText:=V.ToJSON;
    finally
      V.Free;
    end;
  except
    on E:Exception do Failure(AContext,E);
  end;
end;

function TGISModule.Post(const AContext:TWebContext):Boolean;
var Repo:TGISRepository;
    Stream:TMemoryStream;
begin
  result:=AContext.Params.Values['gis']='import';
  if not result then Exit;
  try
    Repo:=PublicRepository(AContext.Params.Values['source']);
    try
      Stream:=TMemoryStream.Create;
      try
        SaveSelection(Repo,AContext.Params.Values['layers'],Stream);
        Stream.Position:=0;
        AContext.SetResponse('application/x-teebi-bidata',Stream);
        Stream:=nil;
      finally
        Stream.Free;
      end;
    finally
      Repo.Free;
    end;
  except
    on E:Exception do Failure(AContext,E);
  end;
end;

end.
