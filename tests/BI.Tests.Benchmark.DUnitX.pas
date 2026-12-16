unit BI.Tests.Benchmark.DUnitX;

interface

uses
  DUnitX.Loggers.Null, DUnitX.TestFramework,
  BI.Benchmark;

type
  TBenchmarkDUnitXLogger=class(TDUnitXNullLogger)
  private
    FSession : TBenchmarkSession;
  protected
    procedure OnBeginTest(const threadId:TThreadID; const Test:ITestInfo); override;
    procedure OnEndTest(const threadId:TThreadID; const Test:ITestResult); override;
    procedure OnTestingStarts(const threadId:TThreadID;
                              testCount,testActiveCount:Cardinal); override;
  public
    Constructor Create(const ASession:TBenchmarkSession);
  end;

implementation

Constructor TBenchmarkDUnitXLogger.Create(const ASession: TBenchmarkSession);
begin
  inherited Create;
  FSession:=ASession;
end;

procedure TBenchmarkDUnitXLogger.OnBeginTest(const threadId: TThreadID;
                                             const Test: ITestInfo);
begin
  FSession.StartTest(Test.FullName);
end;

procedure TBenchmarkDUnitXLogger.OnEndTest(const threadId: TThreadID;
                                           const Test: ITestResult);
begin
  FSession.FinishTest(Test.Test.FullName);
end;

procedure TBenchmarkDUnitXLogger.OnTestingStarts(const threadId:TThreadID;
                                                 testCount,testActiveCount:Cardinal);
begin
  FSession.SetTestCounts(testCount,testActiveCount);
end;

initialization
  // This unit precedes BI.Tests.SummarySamples, which loads data at startup.
  ConfigureSampleStore;
end.
