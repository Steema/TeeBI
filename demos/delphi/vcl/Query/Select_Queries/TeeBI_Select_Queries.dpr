program TeeBI_Select_Queries;

{.$DEFINE FASTMM}
{.$DEFINE LEAKCHECK}

uses
  {$IFDEF FASTMM}
  FastMM5,
  {$ENDIF}
  {$IFDEF LEAKCHECK}
  LeakCheck,
  {$ENDIF }

  Vcl.Forms,
  BI.Demo.AutoRun in '..\..\..\..\BI.Demo.AutoRun.pas',
  Unit24 in 'Unit24.pas' {Form24},
  BI.Tests.SelectSamples in '..\..\..\..\..\tests\BI.Tests.SelectSamples.pas',
  BI.Tests.SummarySamples in '..\..\..\..\..\tests\BI.Tests.SummarySamples.pas',
  BI.Queries.Benchmark in 'BI.Queries.Benchmark.pas';

{$R *.res}

procedure SmokeTest;
begin
  Application.Initialize;
  Application.CreateForm(TTestSQLQueries, TestSQLQueries);
  try
    TestSQLQueries.VerifyAutoRun;
  finally
    TestSQLQueries.Free;
  end;
end;

begin
  {$IFOPT D+}
  ReportMemoryLeaksOnShutdown:=True;
  {$ENDIF}
  //NeverSleepOnMMThreadContention:=True;

  if not RunDemoAutomatically(SmokeTest) then
  begin
    Application.Initialize;
    Application.MainFormOnTaskbar := True;
    Application.CreateForm(TTestSQLQueries, TestSQLQueries);
    Application.Run;
  end;
end.
