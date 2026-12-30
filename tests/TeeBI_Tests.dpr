program TeeBI_Tests;

{$R+}
{$Q+}

// ***************************************************************

// This test project requires DUnit Testing Framework units.
// available at: RAD Studio --> Tools --> Manage Features

// ***************************************************************

{.$DEFINE TESTINSIGHT}

{$IFNDEF TESTINSIGHT}
{$DEFINE USECONSOLE}
{$ENDIF}

{$IFDEF USECONSOLE}
{$APPTYPE CONSOLE}
{$ENDIF}

{$STRONGLINKTYPES ON}
uses
  FastMM5,
  SysUtils,
  {$IFDEF TESTINSIGHT}
  TestInsight.DUnitX,
  {$ENDIF }
  {$IF CompilerVersion>28}
  {$IFDEF USECONSOLE}
  DUnitX.Loggers.Console,
  {$ELSE}
  {$ENDIF }
  {$IF CompilerVersion>30}
  DUnitX.Loggers.XML.NUnit,
  DUnitX.TestRunner,
  DUnitX.TestFramework,
  {$ELSE}
  DUnitX.Loggers.DUnitX.TestRunner,
  {$ENDIF }
  {$ELSE}
  DUnitTestRunner,
  GUITestRunner,
  {$ENDIF }
  BI.Benchmark in 'BI.Benchmark.pas',
  BI.Tests.Benchmark.DUnitX in 'BI.Tests.Benchmark.DUnitX.pas',
  BI.Tests.Expressions in 'BI.Tests.Expressions.pas',
  BI.Tests.TDataItem in 'BI.Tests.TDataItem.pas',
  BI.Tests.Exporting in 'BI.Tests.Exporting.pas',
  BI.Tests.Importing in 'BI.Tests.Importing.pas',
  BI.Tests.PDF in 'BI.Tests.PDF.pas',
  BI.Tests.Queries in 'BI.Tests.Queries.pas',
  BI.Tests.SQLParser in 'BI.Tests.SQLParser.pas',
  BI.Tests.SQLRoundTrip in 'BI.Tests.SQLRoundTrip.pas',
  BI.Expressions.Samples in 'BI.Expressions.Samples.pas',
  BI.Tests.DataCursor in 'BI.Tests.DataCursor.pas';

var benchmarkSession : TBenchmarkSession;

function RunSuite:Boolean;
var runner : ITestRunner;
    results : IRunResults;
begin
  runner:=TDUnitX.CreateRunner;
  runner.UseRTTI:=True;
  {$IFDEF USECONSOLE}
  runner.AddLogger(TDUnitXConsoleLogger.Create(True));
  {$ELSE}
  runner.AddLogger(TDUnitXGuiTestRunner.Create(nil));
  {$ENDIF}
  runner.AddLogger(TBenchmarkDUnitXLogger.Create(benchmarkSession));
  runner.AddLogger(TDUnitXXMLNUnitFileLogger.Create(TDUnitX.Options.XMLOutputFile));
  runner.FailsOnNoAsserts:=False;
  results:=runner.Execute;
  result:=results.AllPassed;
end;

begin
  ReportMemoryLeaksOnShutdown:=True;
{$IFDEF TESTINSIGHT}
  TestInsight.DUnitX.RunRegisteredTests;
  exit;
{$ENDIF}
  try
    TDUnitX.CheckCommandLine;
    benchmarkSession:=TBenchmarkSession.Create('TeeBI_Tests');
    try
      if not benchmarkSession.Run(RunSuite) then
         System.ExitCode:=EXIT_ERRORS;

      {$IFNDEF CI}
      //We don't want this happening when running under CI.
      if TDUnitX.Options.ExitBehavior = TDUnitXExitBehavior.Pause then
      begin
        System.Write('Done.. press <Enter> key to quit.');
        System.Readln;
      end;
      {$ENDIF}

      if DebugHook<>0 then
      begin
        System.Writeln('Press enter key to finish');
        System.Readln;
      end;

    finally
      benchmarkSession.Free;
    end;

  except
    on E: Exception do
    begin
      System.ExitCode:=EXIT_ERRORS;
      System.Writeln(E.ClassName, ': ', E.Message);
    end;
  end;
end.


