unit DrillGeo;

interface

uses BI.DataItem;

function GeoSales(out Counties,Towns:TDataItem):TDataItem;

implementation

uses System.SysUtils, BI.Arrays, BI.Persist;

var LocalGeo:TDataItem;

function GeoSales(out Counties,Towns:TDataItem):TDataItem;
const Products:array[0..2] of string=('A','B','C');
var Geo,Area,ID,Code,Product,Month,Amount:TDataItem;
    I:Integer;
    FileName:string;
begin
  FileName:=ExpandFileName(ExtractFilePath(ParamStr(0))+'..\..\sampledata\Geo.bi');
  if FileExists(FileName) then
  begin
    if LocalGeo=nil then
    begin
      LocalGeo:=TPersistence.Load(FileName);
      TDataPersistence.Load(ChangeFileExt(FileName,'.databi'),LocalGeo,False);
    end;
    Geo:=LocalGeo;
  end
  else
    Geo:=TStore.Load('Geo');
  Area:=Geo['Entities']['Catalonia'];
  Towns:=Area['Municipis'];
  Towns.Load;
  Counties:=Towns['Comarca'].Master.Parent;
  Counties.Load;
  ID:=Towns['ID'];
  result:=TDataItem.Create(True);
  try
    Code:=result.Items.Add('Municipi',ID.Kind);
    Product:=result.Items.Add('Producte',dkText);
    Month:=result.Items.Add('Mes',dkText);
    Amount:=result.Items.Add('Vendes',dkInt32);
    result.Resize(Towns.Count*9);
    for I:=0 to result.Count-1 do
    begin
      Code.CopyFrom(I,ID,I div 9);
      Product.TextData[I]:=Products[(I div 3) mod 3];
      Month.TextData[I]:=Format('2026-%.2d',[1+I mod 3]);
      Amount.Int32Data[I]:=10+((I*173+49) mod 730);
    end;
    Code.Master:=ID;
  except
    result.Free;
    raise;
  end;
end;

initialization
finalization
  LocalGeo.Free;
end.
