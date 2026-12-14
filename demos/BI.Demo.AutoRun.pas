unit BI.Demo.AutoRun;

interface

type
  TDemoSmokeTest=procedure;

// Returns True when --autorun was requested. ExitCode is 0 or 1.
function RunDemoAutomatically(const Test:TDemoSmokeTest):Boolean;

implementation

uses
  System.SysUtils, Vcl.Forms, Winapi.Windows,
  BI.Benchmark;

type
  TAutoRunExceptions=class
    procedure Rethrow(Sender:TObject; E:Exception);
  end;

procedure TAutoRunExceptions.Rethrow(Sender:TObject; E:Exception);
begin
  // VCL routes OnCreate/OnDestroy exceptions to Application.OnException.
  raise Exception.Create(E.ClassName+': '+E.Message);
end;

procedure Report(const MessageText:String; const Output:DWORD);
var
  Handle : THandle;
  Bytes : UTF8String;
  Written : DWORD;
begin
  Handle:=GetStdHandle(Output);
  if (Handle<>0) and (Handle<>INVALID_HANDLE_VALUE) then
  begin
    Bytes:=UTF8String(MessageText+sLineBreak);
    WriteFile(Handle,Bytes[1],Length(Bytes),Written,nil);
  end;
end;

function RunDemoAutomatically(const Test:TDemoSmokeTest):Boolean;
var
  Benchmark : TBenchmarkSession;
  BenchmarkFile : String;
  Index : Integer;
  Handler : TAutoRunExceptions;
  PreviousHandler : TExceptionEvent;
begin
  result:=False;
  for Index:=1 to ParamCount do
      if SameText(ParamStr(Index),'--autorun') then
      begin
        result:=True;
        Break;
      end;

  if not result then
     Exit;

  // The automation process reports errors through its exit code and stderr.
  ReportMemoryLeaksOnShutdown:=False;
  SetErrorMode(SEM_FAILCRITICALERRORS or SEM_NOGPFAULTERRORBOX or SEM_NOOPENFILEERRORBOX);
  Handler:=TAutoRunExceptions.Create;
  Benchmark:=TBenchmarkSession.Create(ChangeFileExt(ExtractFileName(ParamStr(0)),''));
  PreviousHandler:=Application.OnException;
  Application.OnException:=Handler.Rethrow;
  try
    try
      Benchmark.StartTest('Demo.AutoRun');
      try
        Test;
      finally
        Benchmark.FinishTest('Demo.AutoRun');
      end;

      ExitCode:=0;
      Report('PASS '+ExtractFileName(ParamStr(0)),STD_OUTPUT_HANDLE);
      BenchmarkFile:=Benchmark.SaveIfPassed(True);
      Report('Benchmark: '+BenchmarkFile,STD_OUTPUT_HANDLE);
    except
      on E:Exception do
      begin
        ExitCode:=1;
        Report(E.ClassName+': '+E.Message,STD_ERROR_HANDLE);
      end;
    end;
  finally
    Application.OnException:=PreviousHandler;
    Benchmark.Free;
    Handler.Free;
  end;
end;

end.
