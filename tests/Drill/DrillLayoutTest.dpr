program DrillLayoutTest;
{$APPTYPE CONSOLE}
uses System.SysUtils, System.Classes, System.IOUtils, System.JSON,
  BI.Persist, BI.DataItem, BI.Summary, BI.Web.Layout,
  {$IFDEF TESTFMX} FMX.Forms, FMXBI.Visualizer;
  {$ELSE} Vcl.Forms, VCLBI.Visualizer;
  {$ENDIF}

procedure Run;
var Source,Country:TDataItem;
    Composer:TBIComposer;
    Layout:string;
    JSON:TJSONValue;
begin
  Source:=TPersistence.Load('sampledata\DBDemos.bi');
  try
    Country:=Source['country'];
    Composer:=TBIComposer.Create(nil);
    try
      Composer.Groups.Add(Country['Continent']);
      Composer.Groups.Add(Country['Name']);
      Composer.Values.Add(Country['Population']);
      Layout:=Composer.WebLayout('_sample_DBDemos|country',TAggregate.Sum);
      JSON:=TJSONObject.ParseJSONValue(Layout);
      try
        if (JSON=nil) or (JSON.GetValue<string>('children[0].children[0].field.name')<>'Continent') then
           raise Exception.Create('Invalid filter');
      finally
        JSON.Free;
      end;
      TFile.WriteAllBytes('tests\Drill\Population.json',TEncoding.UTF8.GetBytes(Layout));
      Layout:=TBIWebLayout.PreviewURL(Layout);
      if Layout='' then raise Exception.Create('Preview URL too long');
      TFile.WriteAllBytes('tests\Drill\Population.url.txt',TEncoding.UTF8.GetBytes(Layout));
      if TBIWebLayout.PreviewURL('{"id":"'+StringOfChar('a',8100)+'"}')<>'' then
         raise Exception.Create('Missing URL limit');
      Writeln('OK  Population.json');
    finally
      Composer.Free;
    end;
  finally
    Source.Free;
  end;
end;

begin
  try
    Application.Initialize;
    Run;
  except
    on E:Exception do begin Writeln(E.Message); ExitCode:=1; end;
  end;
end.
