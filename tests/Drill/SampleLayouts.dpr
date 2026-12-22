program SampleLayouts;
{$APPTYPE CONSOLE}
uses System.SysUtils, System.Classes, System.IOUtils, BI.Web.Layout, BI.DataItem, BI.Summary, DrillSamples;

procedure Generate(const Samples:TDrillSamples; const Name,Filter:string);
var Layout:string;
begin
  Layout:=TBIWebLayout.Explore(Samples.Load(Name),'_sample_'+Name,Filter);
  TFile.WriteAllBytes(Name+'.json',TEncoding.UTF8.GetBytes(Layout));
  Writeln(Name,' ',Length(Layout),' bytes');
end;

procedure GenerateDrill(const Samples:TDrillSamples);
const Folder='_sample_AdventureWorksDW|FactInternetSales';
var DB,Sales,Category,Amount:TDataItem;

  procedure Save(const Name,Layout:string);
  begin
    TFile.WriteAllBytes(Name+'.layout.json',TEncoding.UTF8.GetBytes(Layout));
    Writeln(Name,' ',Length(Layout),' bytes');
  end;

begin
  DB:=Samples.Load('AdventureWorksDW');
  Sales:=DB['FactInternetSales'];
  Amount:=Sales['SalesAmount'];
  Category:=DB['DimProductCategory']['EnglishProductCategoryName'];
  Save('DrillProducts',TBIWebLayout.Dashboard(Folder,'',[Category],Amount,TAggregate.Sum));
  Save('DrillTerritories',TBIWebLayout.Dashboard(Folder,'',[Category],Amount,TAggregate.Sum,
    False,0,DB['DimSalesTerritory']['SalesTerritoryGroup']));
  Save('DrillCalendar',TBIWebLayout.Dashboard(Folder,'',[Sales['OrderDate']],Amount,TAggregate.Sum,True));
end;

var Samples:TDrillSamples;
begin
  Samples:=TDrillSamples.Create;
  try
    if SameText(ParamStr(1),'--drill') then
    begin
      GenerateDrill(Samples);
      Exit;
    end;
    Generate(Samples,'AdventureWorksDW','SalesTerritoryKey');
    Generate(Samples,'Eurostat','CountryCode');
    Generate(Samples,'GEBCO','');
  finally
    Samples.Free;
  end;
end.
