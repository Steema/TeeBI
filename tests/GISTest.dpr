program GISTest;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.IOUtils, BI.Arrays, BI.JSON, BI.DataItem, BI.DataSource, BI.GIS;

const
  Layer='{"type":"FeatureCollection","features":['+
    '{"type":"Feature","id":123,"geometry":{"type":"Point","coordinates":[2.25,41,5]},'+
    '"properties":{"Name":"Girona","Active":true,"Value":2,"Geometry":"original","Code":null}},'+
    '{"type":"Feature","geometry":null,"properties":{"Value":1.5,"Code":12345678901,"Info":[1,2]}},'+
    '{"type":"Feature","geometry":{"type":"MultiPolygon","coordinates":[[[[0,0],[3,0],[3,3],[0,0]],'+
    '[[1,0.2],[2,0.2],[2,0.4],[1,0.2]]]]},"properties":null}]}';

procedure Check(OK:Boolean; const Msg:String);
begin
  if not OK then raise Exception.Create(Msg);
end;

procedure Reject(const S:String);
begin
  try
    TBIGeoJSON.ImportText(S).Free;
  except
    on EGeoJSON do Exit;
  end;
  raise Exception.Create('Invalid input accepted: '+S);
end;

var D:TDataItem;
    Path:String;
begin
  Path:=TPath.Combine(TPath.GetTempPath,TPath.GetRandomFileName+'.geojson');
  TFile.WriteAllText(Path,Layer,TEncoding.UTF8);
  try
    D:=TBIFileSource.FromFile(Path);
    try
      Check(D.Count=3,'row count');
      Check(D['Name'].TextData[0]='Girona','name');
      Check(D['Active'].BooleanData[0],'boolean');
      Check(D['FeatureID'].Int64Data[0]=123,'id');
      Check(D['Longitude'].DoubleData[0]=2.25,'longitude');
      Check(D['Latitude'].DoubleData[0]=41,'latitude');
      Check(D['Geometry'].Missing[1] and D['Latitude'].Missing[2],'missing geometry');
      Check(D['GeometryType'].TextData[2]='MultiPolygon','type');
      Check(Pos('0.4',D['Geometry'].TextData[2])>0,'interior ring');
      Check(D['Property_Geometry'].TextData[0]='original','name collision');
      Check(D['Code'].Missing[0] and D['Code'].Missing[2],'missing attribute');
      Check(D['Code'].Int64Data[1]=12345678901,'int64');
      Check(D['Value'].DoubleData[1]=1.5,'double');
      Check(D['Info'].TextData[1]='[1,2]','nested attribute');
    finally
      D.Free;
    end;
  finally
    TFile.Delete(Path);
  end;
  D:=TBIGeoJSON.ImportText('{"type":"FeatureCollection","features":[]}');
  try Check(D.Count=0,'empty collection'); finally D.Free end;
  D:=TBIGeoJSON.ImportText('{"type":"GeometryCollection","geometries":[{"type":"Point","coordinates":[1,2]}]}');
  try Check(D.Count=1,'collection'); finally D.Free end;
  D:=TBIGeoJSON.ImportText('{"type":"Feature","properties":{"a":false},"geometry":{"type":"LineString","coordinates":[[1,2],[3,4]]}}');
  try Check(not D['a'].BooleanData[0],'single feature'); finally D.Free end;
  D:=TBIGeoJSON.ImportText('{"type":"Feature","properties":{"source":null},"geometry":'+
    '{"type":"MultiPolygon","coordinates":[[[[0,0],[1,0],[1,1],[0,0]]]]}}');
  try
    Check((D.Items.Find('Longitude')=nil) and (D.Items.Find('Latitude')=nil),'polygon coordinates');
    Check((D.Items.Find('FeatureID')=nil) and (D.Items.Find('CRS')=nil),'empty metadata');
    Check(D['source'].Missing[0] and (D['GeometryType'].TextData[0]='MultiPolygon'),'source schema');
  finally D.Free end;
  Reject('null');
  Reject('{"type":"Point","coordinates":[1]}');
  Reject('{"type":"FeatureCollection","features":[null]}');
  Reject('{"type":"Polygon","coordinates":[[[0,0],[1,0],[1,1],[0,2]]]}');
  Writeln('GeoJSON tests passed');
end.
