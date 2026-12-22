program GISRepositoryTest;
{$APPTYPE CONSOLE}

uses System.SysUtils, BI.Arrays, BI.DataItem, BI.GIS.Repository;

type
  TFixture=class(TGISRepository)
    Failure:Integer;
    function Fetch(const URL:String):String; override;
  end;

procedure Check(OK:Boolean; const S:String);
begin
  if not OK then raise Exception.Create(S);
end;

function TFixture.Fetch(const URL:String):String;
const
  Prefix='{"type":"FeatureCollection","numberMatched":2,"features":['+
         '{"type":"Feature","geometry":{"type":"Point","coordinates":[2,41]},"properties":';
begin
  if URL.Contains('GetCapabilities') then
    case Failure of
      5: Exit('<WFS_Capabilities version="1.1.0">'+#13#10+
              '<!-- service --><FeatureTypeList><FeatureType><Name>places</Name>'+
              '<DefaultSRS>EPSG:4326</DefaultSRS><Abstract>A &amp; B</Abstract>'+
              '</FeatureType></FeatureTypeList><Format>geojson</Format></WFS_Capabilities>');
      6: Exit('<!DOCTYPE WFS_Capabilities><WFS_Capabilities/>');
      7: Exit('<Other/>');
    end;
  if URL.Contains('GetCapabilities') then
    Exit('<wfs:WFS_Capabilities xmlns:wfs="http://www.opengis.net/wfs/2.0" version="2.0.0">'+
         '<wfs:FeatureTypeList><wfs:FeatureType><wfs:Name>ns:town</wfs:Name>'+
         '<wfs:Title>Town</wfs:Title></wfs:FeatureType></wfs:FeatureTypeList></wfs:WFS_Capabilities>');
  if URL.Contains('/services?') then Exit('{"services":[{"name":"City","type":"FeatureServer"}]}');
  if URL.Contains('/FeatureServer?') then
    Exit('{"layers":[{"id":2,"name":"Town"}],"maxRecordCount":1}');
  if URL.Contains('/ogc?') then Exit('{"links":[{"rel":"data","href":"/collections"}]}');
  if URL.Contains('/collections?') or URL.EndsWith('/collections') then
    Exit('{"collections":[{"id":"town","title":"Town","links":[{"rel":"items","href":"/places"}]}]}');
  case Failure of
    1: Exit(Prefix+'{"value":1}}]}');
    2: Exit(Prefix+'{"value":1}}],"links":[{"rel":"next","href":"?cursor=b"}]}');
    3: Exit('{"error":{"message":"Unavailable"}}');
    4: Exit(Prefix+'{"value":1}}],"links":[{"rel":"next","href":"https://other.example/items"}]}');
  end;
  if URL.Contains('startIndex=1') or URL.Contains('resultOffset=1') or URL.Contains('cursor=b') then
     Exit(Prefix+'{"value":2.5,"late":true}}],"exceededTransferLimit":false}');
  if URL.Contains('/places?') then
     Exit(Prefix+'{"value":1}}],"links":[{"rel":"next","href":"?cursor=b"}]}');
  Check((URL.Contains('typeNames=ns%3Atown') and URL.Contains('startIndex=0')) or
        (URL.Contains('/FeatureServer/2/query?f=geojson') and URL.Contains('resultOffset=0')),URL);
  result:=Prefix+'{"value":1}}],"exceededTransferLimit":true}';
end;

procedure Test(const S:String; K:TGISServiceKind);
var R:TFixture;
    L:TGISLayers;
    D:TDataItem;
    I:Integer;
begin
  R:=TFixture.Create('https://example.org/'+S);
  try
    L:=R.Layers;
    Check((Length(L)=1) and (R.Kind=K) and (L[0].Title='Town'),S);
    D:=R.Import(L[0]);
    try
      Check((D.Count=2) and D['late'].Missing[0] and D['late'].BooleanData[1] and
        (D['value'].DoubleData[1]=2.5) and (D['Longitude'].DoubleData[0]=2),S);
    finally
      D.Free;
    end;
    if K=gisWFS then
    begin
      R.Failure:=5;
      L:=R.Layers;
      Check((Length(L)=1) and (L[0].Version='1.1.0') and (L[0].Title='places') and
            (L[0].Description='A & B') and (L[0].CRS='EPSG:4326') and
            (L[0].OutputFormat='geojson'),'WFS without namespace prefix');
      for I:=6 to 7 do
      begin
        R.Failure:=I;
        try
          R.Layers;
          raise Exception.Create('Invalid WFS document accepted');
        except
          on E:EGISRepository do Continue;
        end;
      end;
    end;
    if K=gisOGCFeatures then
      for I:=1 to 4 do
      begin
        R.Failure:=I;
        try
          R.Import(L[0]).Free;
          raise Exception.Create('Invalid response accepted');
        except
          on E:EGISRepository do Continue;
        end;
      end;
  finally
    R.Free;
  end;
  Writeln(S,' passed');
end;

begin
  Test('wfs',gisWFS);
  Test('rest/services',gisArcGIS);
  Test('ogc',gisOGCFeatures);
end.
