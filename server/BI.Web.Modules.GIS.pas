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

uses {$IFDEF LINUX}System.Curl, Posix.SysSocket,{$ENDIF} System.Classes, System.SysUtils, System.JSON,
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
  result.AddPair('Barcelona '+#$B7+' Transport','https://services.arcgis.com/fwF8e4aLR6TRWtqM/ArcGIS/rest/services/Barcelona/FeatureServer');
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

{$IFDEF LINUX}
type
  TPublicGISRepository=class(TGISRepository)
  protected
    function Download(const Address:String):String; override;
  end;

// Check the address curl actually connects to, including retries and pagination.
function PublicSocket(Context:Pointer; Purpose:TCurlsocktype; Addr:pcurl_sockaddr):curl_socket_t; cdecl;
var IP:PByte;
begin
  result:=CURL_SOCKET_BAD;
  if (Addr.family<>AF_INET) or (Addr.addrlen<8) then Exit;
  IP:=PByte(@Addr.addr);
  if not (((IP[2]=0) and (IP[3]=80)) or ((IP[2]=1) and (IP[3]=187))) then Exit;
  Inc(IP,4);
  case IP[0] of
    0,10,127,224..255: Exit;
    100: if IP[1] in [64..127] then Exit;
    169: if IP[1]=254 then Exit;
    172: if IP[1] in [16..31] then Exit;
    192: if (IP[1] in [0,168]) or ((IP[1]=88) and (IP[2]=99)) then Exit;
    198: if (IP[1] in [18,19]) or ((IP[1]=51) and (IP[2]=100)) then Exit;
    203: if (IP[1]=0) and (IP[2]=113) then Exit;
  end;
  result:=Posix.SysSocket.socket(Addr.family,Addr.socktype,Addr.protocol);
end;

function ReceiveGIS(Buffer:Pointer; Size,Count:NativeUInt; Context:Pointer):NativeUInt; cdecl;
const MaxPage=64*1024*1024;
var Stream:TMemoryStream;
begin
  Stream:=TMemoryStream(Context);
  result:=0;
  try
    if (Size=1) and (Count<=MaxPage-Stream.Size) then
       result:=Stream.Write(Buffer^,Integer(Count));
  except
    result:=0;
  end;
end;

function TPublicGISRepository.Download(const Address:String):String;
var Handle:PCURL;
    Data:TMemoryStream;
    Encoded:UTF8String;
    Status:NativeInt;
  procedure Check(Code:CURLcode);
  begin
    if Code<>CURLE_OK then raise EGISRepository.Create('GIS connection failed');
  end;
begin
  if (Length(Address)>16384) or Address.Contains('\') or
     Address.Contains(#0) then raise EGISRepository.Create('Invalid GIS address');
  Encoded:=UTF8String(Address);
  Handle:=curl_easy_init();
  if Handle=nil then raise EGISRepository.Create('GIS connection unavailable');
  try
    Data:=TMemoryStream.Create;
    try
      Check(curl_easy_setopt(Handle,CURLOPT_URL,PAnsiChar(Encoded)));
      Check(curl_easy_setopt(Handle,CURLOPT_PROXY,PAnsiChar(AnsiString(''))));
      Check(curl_easy_setopt(Handle,CURLOPT_PROTOCOLS,NativeInt(CURLPROTO_HTTP or CURLPROTO_HTTPS)));
      Check(curl_easy_setopt(Handle,CURLOPT_IPRESOLVE,NativeInt(CURL_IPRESOLVE_V4)));
      Check(curl_easy_setopt(Handle,CURLOPT_OPENSOCKETFUNCTION,@PublicSocket));
      Check(curl_easy_setopt(Handle,CURLOPT_CONNECTTIMEOUT,NativeInt(10)));
      Check(curl_easy_setopt(Handle,CURLOPT_TIMEOUT,NativeInt(60)));
      Check(curl_easy_setopt(Handle,CURLOPT_NOSIGNAL,NativeInt(1)));
      Check(curl_easy_setopt(Handle,CURLOPT_WRITEFUNCTION,@ReceiveGIS));
      Check(curl_easy_setopt(Handle,CURLOPT_WRITEDATA,Pointer(Data)));
      Check(curl_easy_perform(Handle));
      Check(curl_easy_getinfo(Handle,CURLINFO_RESPONSE_CODE,@Status));
      if Status<>200 then raise EGISRepository.Create('GIS HTTP '+IntToStr(Status));
      SetString(Encoded,PAnsiChar(Data.Memory),Data.Size);
      result:=String(Encoded).Trim;
      if result.Contains('<!DOCTYPE') then raise EGISRepository.Create('Invalid GIS document');
    finally
      Data.Free;
    end;
  finally
    curl_easy_cleanup(Handle);
  end;
end;
{$ENDIF}

function PublicRepository(const URL:String):TGISRepository;
{$IFDEF LINUX}
var C:Char;
begin
  if (Length(URL)>8192) or URL.Contains('@') then raise EGISRepository.Create('Invalid GIS URL');
  for C in URL do
    if C<=' ' then raise EGISRepository.Create('Invalid GIS URL');
  result:=TPublicGISRepository.Create(URL);
end;
{$ELSE}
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

{$ENDIF}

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
  var Action:=C.Params.Values['gis'];
  if (Action<>'repositories') and (Action<>'layers') and (Action<>'import') then
     Action:='unknown';
  TWebLogs.DebugMsg('GIS: '+E.ClassName+': '+Copy(E.Message.Replace(#13,' ').Replace(#10,' '),1,256)+' at 0x'+IntToHex(NativeUInt(ExceptAddr),SizeOf(Pointer)*2)+
                    ' action='+Action+' source_length='+IntToStr(Length(C.Params.Values['source']))+
                    ' layers_length='+IntToStr(Length(C.Params.Values['layers'])));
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
      if AContext.Params.Values['source'].Trim='' then
      begin
        AContext.SetStatusCode(400);
        AContext.ContentType:='application/json; charset=utf-8';
        AContext.ContentText:='{"error":"missing_source","message":"A GIS repository URL is required."}';
        Exit;
      end;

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
