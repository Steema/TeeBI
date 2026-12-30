unit BI.GIS.Repository;

interface

{$IF CompilerVersion>=29}

uses System.SysUtils, BI.Arrays, BI.DataItem;

type
  EGISRepository=class(EBIException);
  TGISServiceKind=(gisAuto,gisWFS,gisArcGIS,gisOGCFeatures);
  TGISLayer=record
    Service:TGISServiceKind;
    ID,Title,Description,GeometryType,CRS:String;
    URL,Version,OutputFormat:String;
    PageSize:Integer;
  end;
  TGISLayers=TArray<TGISLayer>;

  TGISRepository=class
  private
    FURL:String;
    FKind:TGISServiceKind;
    function DiscoverWFS(const Text:String):TGISLayers;
    function DiscoverJSON(const URL,Text:String):TGISLayers;
  protected
    function Download(const Address:String):String; virtual;
    function Fetch(const URL:String):String; virtual;
  public
    constructor Create(const URL:String; Kind:TGISServiceKind=gisAuto);
    function Layers:TGISLayers;
    function Import(const Layer:TGISLayer):TDataItem;
    property URL:String read FURL;
    property Kind:TGISServiceKind read FKind;
  end;
{$ENDIF}

implementation

{$IF CompilerVersion>=29}

uses System.Classes, BI.JSON.Standard, BI.Web.Net, System.Net.URLClient,
     System.NetEncoding, System.Generics.Collections,
     BI.XMLData, BI.GIS;

const MaxPages=1000;

procedure Require(OK:Boolean; const Msg:String);
begin
  if not OK then raise EGISRepository.Create(Msg);
end;

function Path(const URL:String):String;
begin
  result:=URL.Split(['?'])[0].TrimRight(['/']);
end;

function AppendPath(const URL,S:String):String;
var P:Integer;
begin
  result:=Path(URL)+'/'+S;
  P:=Pos('?',URL);
  if P>0 then result:=result+Copy(URL,P,MaxInt);
end;

function Encode(const S:String):String;
begin
  result:=TNetEncoding.URL.Encode(S).Replace('+','%20');
end;

function Query(const URL,Params:String):String;
var Part,Key:String;
    P:Integer;
begin
  P:=Pos('?',URL);
  if P=0 then Exit(URL+'?'+Params);
  result:=Copy(URL,1,P)+Params;
  for Part in Copy(URL,P+1,MaxInt).Split(['&']) do
  begin
    Key:=LowerCase(Part.Split(['='])[0]);
    if (Key<>'') and not ('&'+LowerCase(Params)).Contains('&'+Key+'=') then
       result:=result+'&'+Part;
  end;
end;

function Resolve(const Base,Href:String):String;
var U,B:TURI;
begin
  B:=TURI.Create(Base);
  if Href.StartsWith('?') then result:=Base.Split(['?'])[0]+Href
  else if Href.StartsWith('//') then result:=B.Scheme+':'+Href
  else if Href.Contains('://') then result:=Href
  else result:=TURI.PathRelativeToAbs(Href,B);
  U:=TURI.Create(result);
  Require(SameText(U.Host,B.Host) and SameText(U.Scheme,B.Scheme) and
          (U.Port=B.Port),'Cross-origin GIS link');
end;

constructor TGISRepository.Create(const URL:String; Kind:TGISServiceKind);
begin
  inherited Create;
  FURL:=URL.Trim;
  if Pos('#',FURL)>0 then
     FURL:=Copy(FURL,1,Pos('#',FURL)-1);
  FKind:=Kind;
  Require(FURL.StartsWith('https://',True) or FURL.StartsWith('http://',True),
          'Expected an HTTP or HTTPS repository');
end;

function TGISRepository.Fetch(const URL:String):String;
begin
  result:=Download(Resolve(FURL,URL));
end;

function TGISRepository.Download(const Address:String):String;
var Status:Integer;
begin
  result:=TBIHttpClient.GetUTF8NoRedirect(Address,10000,60000,Status).Trim;
  Require(Status=200,'GIS HTTP '+IntToStr(Status));
end;

function Obj(V:TJSONValue):TJSONObject;
begin
  Require(V is TJSONObject,'Expected a GIS JSON object');
  result:=TJSONObject(V);
end;

function Arr(V:TJSONValue):TJSONArray;
begin
  Require(V is TJSONArray,'Expected a GIS JSON array');
  result:=TJSONArray(V);
end;

function Str(O:TJSONObject; const Key:String; const Fallback:String=''):String;
var V:TJSONValue;
begin
  V:=TStandardJSON.Member(O,Key);
  if (V=nil) or (V is TJSONNull) then result:=Fallback
  else result:=V.Value;
end;

function Parse(const Text:String):TJSONObject;
var V:TJSONValue;
begin
  V:=TJSONObject.ParseJSONValue(Text);
  try
    result:=Obj(V);
    if TStandardJSON.Member(result,'error')<>nil then
       raise EGISRepository.Create(Str(Obj(TStandardJSON.Member(result,'error')),'message','GIS service error'));
  except
    V.Free;
    raise;
  end;
end;

function Link(O:TJSONObject; const URL,Rel:String):String;
var V:TJSONValue;
    L:TJSONObject;
    Mime,Href:String;
begin
  result:='';
  if TStandardJSON.Member(O,'links')=nil then Exit;
  for V in Arr(TStandardJSON.Member(O,'links')) do
  begin
    L:=Obj(V);
    Mime:=LowerCase(Str(L,'type'));
    Href:=Str(L,'href');
    if (Str(L,'rel')=Rel) and (Href<>'') and
       ((Mime='') or Mime.Contains('json')) then
       Exit(Resolve(URL,Href));
  end;
end;

function TGISRepository.DiscoverWFS(const Text:String):TGISLayers;
var XML:TXmlEngine;
    List:TList<TGISLayer>;
    Format,Version:String;

  function Child(const Key:String):String;
  var I:Integer;
  begin
    for I:=0 to XML.Count-1 do
    begin
      XML.Item(I);
      try
        if XML.LocalName=Key then Exit(XML.Text);
      finally
        XML.Parent;
      end;
    end;
    result:='';
  end;

  procedure Visit;
  var I:Integer;
      L:TGISLayer;
      S:String;
  begin
    if XML.LocalName='FeatureType' then
    begin
      L:=Default(TGISLayer);
      L.Service:=gisWFS;
      L.ID:=Child('Name');
      Require(L.ID<>'','Missing WFS layer name');
      L.Title:=Child('Title');
      if L.Title='' then L.Title:=L.ID;
      L.Description:=Child('Abstract');
      L.CRS:=Child('DefaultCRS');
      if L.CRS='' then L.CRS:=Child('DefaultSRS');
      if L.CRS='' then L.CRS:=Child('SRS');
      L.Version:=Version;
      L.URL:=FURL;
      L.PageSize:=1000;
      List.Add(L);
    end
    else if (XML.LocalName='Value') or (XML.LocalName='Format') then
    begin
      S:=XML.Text.Trim;
      if SameText(S,'application/json') or SameText(S,'application/geo+json') or
         SameText(S,'json') or SameText(S,'geojson') then Format:=S;
    end
    else
      for I:=0 to XML.Count-1 do
      begin
        XML.Item(I);
        Visit;
        XML.Parent;
      end;
  end;

var I:Integer;
begin
  Require(not UpperCase(Text).Contains('<!DOCTYPE'),'WFS DTD is not supported');
  XML:=TBIXML.CreateParser;
  try
    XML.FromString(Text);
    Require(XML.IsValid and (XML.LocalName='WFS_Capabilities'),'Expected WFS capabilities');
    Version:=XML.GetAttribute('version');
    Format:='application/json';
    List:=TList<TGISLayer>.Create;
    try
      Visit;
      result:=List.ToArray;
      for I:=0 to High(result) do result[I].OutputFormat:=Format;
    finally
      List.Free;
    end;
  finally
    XML.Free;
  end;
  FKind:=gisWFS;
end;
function TGISRepository.DiscoverJSON(const URL,Text:String):TGISLayers;
var List:TList<TGISLayer>;
    Seen:TStringList;

  procedure ReadCatalog(const Address,Body:String);
  var Root,O:TJSONObject;
      V:TJSONValue;
      Next,ID,Service:String;
      Arc,Single:Boolean;

    procedure AddLayer(Item:TJSONObject);
    var L:TGISLayer;
    begin
      L:=Default(TGISLayer);
      L.ID:=Str(Item,'id');
      Require(L.ID<>'','Missing layer identifier');
      L.Description:=Str(Item,'description');
      L.PageSize:=1000;
      if Arc then
      begin
        if SameText(Str(Item,'type'),'Group Layer') or
           ((TStandardJSON.Member(Item,'subLayerIds') is TJSONArray) and
           (Arr(TStandardJSON.Member(Item,'subLayerIds')).Count>0)) then Exit;
        L.Service:=gisArcGIS;
        L.Title:=Str(Item,'name',L.ID);
        L.GeometryType:=Str(Item,'geometryType');
        L.PageSize:=StrToIntDef(Str(Item,'maxRecordCount',Str(Root,'maxRecordCount')),1000);
        if (L.PageSize<1) or (L.PageSize>1000) then L.PageSize:=1000;
        L.URL:=Address;
        if not Single then L.URL:=AppendPath(Address,Encode(L.ID));
        L.URL:=AppendPath(L.URL,'query');
      end
      else
      begin
        L.Service:=gisOGCFeatures;
        L.Title:=Str(Item,'title',L.ID);
        L.URL:=Link(Item,Address,'items');
        if L.URL='' then L.URL:=AppendPath(Address,Encode(L.ID)+'/items');
      end;
      List.Add(L);
    end;

  begin
    Require((Seen.Count<MaxPages) and (Seen.IndexOf(Address)<0),'Repeated or excessive GIS catalog pages');
    Seen.Add(Address);
    Root:=Parse(Body);
    try
      Single:=(TStandardJSON.Member(Root,'id')<>nil) and (TStandardJSON.Member(Root,'name')<>nil);
      Arc:=Single or (TStandardJSON.Member(Root,'layers')<>nil) or
           (TStandardJSON.Member(Root,'services')<>nil) or (TStandardJSON.Member(Root,'folders')<>nil);
      if Arc then
      begin
        Require(FKind in [gisAuto,gisArcGIS],'Unexpected ArcGIS catalog');
        FKind:=gisArcGIS;
        if Single then AddLayer(Root)
        else if TStandardJSON.Member(Root,'layers')<>nil then
          for V in Arr(TStandardJSON.Member(Root,'layers')) do AddLayer(Obj(V))
        else if TStandardJSON.Member(Root,'services')<>nil then
          for V in Arr(TStandardJSON.Member(Root,'services')) do
          begin
            O:=Obj(V);
            Service:=Str(O,'type');
            if SameText(Service,'FeatureServer') or SameText(Service,'MapServer') then
            begin
              ID:=Str(O,'name');
              if ID.Contains('/') and not Path(Address).EndsWith('/services',True) then
                 ID:=ID.Substring(ID.LastIndexOf('/')+1);
              Next:=AppendPath(Address,Encode(ID).Replace('%2F','/',[rfIgnoreCase])+'/'+Service);
              ReadCatalog(Next,Fetch(Next));
            end;
          end;
        if TStandardJSON.Member(Root,'folders')<>nil then
          for V in Arr(TStandardJSON.Member(Root,'folders')) do
          begin
            Next:=AppendPath(Address,Encode(V.Value));
            ReadCatalog(Next,Fetch(Next));
          end;
      end
      else
      begin
        Require(FKind in [gisAuto,gisOGCFeatures],'Unexpected OGC catalog');
        if TStandardJSON.Member(Root,'collections')<>nil then
        begin
          FKind:=gisOGCFeatures;
          for V in Arr(TStandardJSON.Member(Root,'collections')) do AddLayer(Obj(V));
          Next:=Link(Root,Address,'next');
        end
        else
        begin
          Next:=Link(Root,Address,'data');
          if (Next='') and (TStandardJSON.Member(Root,'links')<>nil) and
             not Path(Address).EndsWith('/collections',True) then
             Next:=AppendPath(Address,'collections');
          Require(Next<>'','Expected an OGC collections catalog');
        end;
        if Next<>'' then ReadCatalog(Next,Fetch(Next));
      end;
    finally
      Root.Free;
    end;
  end;

begin
  Seen:=TStringList.Create;
  List:=TList<TGISLayer>.Create;
  try
    Seen.CaseSensitive:=True;
    ReadCatalog(URL,Text);
    result:=List.ToArray;
  finally
    Seen.Free;
    List.Free;
  end;
end;

function TGISRepository.Layers:TGISLayers;
var S,Address,Body:String;
begin
  S:=LowerCase(FURL);
  if (FKind=gisWFS) or ((FKind=gisAuto) and
     (S.Contains('service=wfs') or LowerCase(Path(FURL)).EndsWith('/wfs'))) then
     Exit(DiscoverWFS(Fetch(Query(FURL,'service=WFS&request=GetCapabilities'))));

  Address:=Query(FURL,'f=json');
  try
    Body:=Fetch(Address);
    if Body.StartsWith('{') and ((FKind<>gisOGCFeatures) or
       Body.Contains('"collections"') or Body.Contains('"links"')) then
       Exit(DiscoverJSON(Address,Body));
    if Body.Contains('WFS_Capabilities') then Exit(DiscoverWFS(Body));
  except
    on E:EGISRepository do
       if (FKind in [gisArcGIS,gisWFS]) or S.Contains('/rest/services') or
          S.Contains('featureserver') or Path(FURL).EndsWith('/collections',True) then raise;
  end;
  if (FKind<>gisArcGIS) and not Path(FURL).EndsWith('/collections',True) then
  begin
    Address:=Query(AppendPath(FURL,'collections'),'f=json');
    try
      Body:=Fetch(Address);
      if Body.StartsWith('{') then Exit(DiscoverJSON(Address,Body));
    except
      on E:EGISRepository do if FKind<>gisAuto then raise;
    end;
  end;
  Require(FKind=gisAuto,'Unrecognized GIS catalog');
  result:=DiscoverWFS(Fetch(Query(FURL,'service=WFS&request=GetCapabilities')));
end;

function PageURL(const L:TGISLayer; Offset:Integer):String;
var Params:String;
begin
  case L.Service of
    gisWFS:
      begin
        Params:='service=WFS&request=GetFeature&version='+Encode(L.Version)+
                '&outputFormat='+Encode(L.OutputFormat)+'&srsName=EPSG%3A4326';
        if L.Version.StartsWith('2.') then
           Params:=Params+'&typeNames='+Encode(L.ID)+'&count='+IntToStr(L.PageSize)+
                   '&startIndex='+IntToStr(Offset)
        else Params:=Params+'&typeName='+Encode(L.ID);
      end;
    gisArcGIS:
      Params:='f=geojson&where=1%3D1&outFields=*&returnGeometry=true&outSR=4326'+
              '&resultOffset='+IntToStr(Offset)+'&resultRecordCount='+IntToStr(L.PageSize);
    gisOGCFeatures: Params:='f=json&limit='+IntToStr(L.PageSize);
  else
    raise EGISRepository.Create('Unknown layer service');
  end;
  result:=Query(L.URL,Params);
end;

function TGISRepository.Import(const Layer:TGISLayer):TDataItem;
var Root,Page:TJSONObject;
    Rows,Batch:TJSONArray;
    V:TJSONValue;
    Address,Next,Body,Previous:String;
    Seen:TStringList;
    Total:Int64;
    More:Boolean;
begin
  Require((Layer.PageSize>0) and (Layer.URL<>''),'Invalid GIS layer');
  Address:=PageURL(Layer,0);
  Seen:=TStringList.Create;
  Root:=TJSONObject.Create;
  try
    Seen.CaseSensitive:=True;
    Rows:=TJSONArray.Create;
    Root.AddPair('type','FeatureCollection');
    Root.AddPair('features',Rows);
    Total:=-1;
    repeat
      Require((Seen.Count<MaxPages) and (Seen.IndexOf(Address)<0),'Repeated or excessive GIS pages');
      Seen.Add(Address);
      Body:=Fetch(Address);
      Require(Body.StartsWith('{'),'Expected GeoJSON from '+Layer.ID);
      Page:=Parse(Body);
      try
        Require(Str(Page,'type')='FeatureCollection','Expected a GeoJSON FeatureCollection');
        Batch:=Arr(TStandardJSON.Member(Page,'features'));
        Body:=TStandardJSON.Serialize(Batch);
        Require((Batch.Count=0) or (Previous<>Body),'Server repeated a GIS page');
        Previous:=Body;
        if (Rows.Count=0) and (TStandardJSON.Member(Page,'crs')<>nil) then
           Root.AddPair('crs',TJSONValue(TStandardJSON.Member(Page,'crs').Clone));
        for V in Batch do Rows.AddElement(TJSONValue(V.Clone));
        Total:=StrToInt64Def(Str(Page,'numberMatched',Str(Page,'totalFeatures')),Total);
        Next:=Link(Page,Address,'next');
        if (Next='') and (Layer.Service=gisWFS) and (Str(Page,'next')<>'') then
           Next:=Resolve(Address,Str(Page,'next'));
        if Next='' then
        begin
          More:=False;
          case Layer.Service of
            gisArcGIS:
              if TStandardJSON.Member(Page,'exceededTransferLimit')<>nil then
                 More:=SameText(Str(Page,'exceededTransferLimit'),'true')
              else if Total>=0 then More:=Rows.Count<Total
              else More:=Batch.Count>=Layer.PageSize;
            gisWFS:
              if Layer.Version.StartsWith('2.') then
                if Total>=0 then More:=Rows.Count<Total
                else More:=Batch.Count>=Layer.PageSize;
          end;
          if More then Next:=PageURL(Layer,Rows.Count);
        end;
        Require((Batch.Count>0) or (Next=''),'Empty intermediate GIS page');
        Address:=Next;
      finally
        Page.Free;
      end;
    until Address='';
    Require((Total<0) or (Rows.Count=Total),'Incomplete GIS layer: '+Layer.ID);
    result:=TBIGeoJSON.ImportObject(Root);
    result.Name:=Layer.ID;
  finally
    Root.Free;
    Seen.Free;
  end;
end;
{$ENDIF}

end.

