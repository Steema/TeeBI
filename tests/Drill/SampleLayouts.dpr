program SampleLayouts;
{$APPTYPE CONSOLE}
uses System.SysUtils, System.Classes, System.IOUtils, BI.Web.Layout, DrillSamples;

procedure Generate(const Samples:TDrillSamples; const Name,Filter:string);
var Layout:string;
begin
  Layout:=TBIWebLayout.Explore(Samples.Load(Name),'_sample_'+Name,Filter);
  TFile.WriteAllBytes(Name+'.json',TEncoding.UTF8.GetBytes(Layout));
  Writeln(Name,' ',Length(Layout),' bytes');
end;

var Samples:TDrillSamples;
begin
  Samples:=TDrillSamples.Create;
  try
    Generate(Samples,'AdventureWorksDW','SalesTerritoryKey');
    Generate(Samples,'Eurostat','CountryCode');
    Generate(Samples,'GEBCO','');
  finally
    Samples.Free;
  end;
end.
