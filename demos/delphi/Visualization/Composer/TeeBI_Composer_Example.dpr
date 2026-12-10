program TeeBI_Composer_Example;

uses
  Vcl.Forms,
  BI.Demo.AutoRun in '..\..\..\BI.Demo.AutoRun.pas',
  Unit_Composer_Main in 'Unit_Composer_Main.pas' {MainForm},
  BI.Tests.SummarySamples in '..\..\..\..\tests\BI.Tests.SummarySamples.pas';

{$R *.res}

procedure SmokeTest;
begin
  Application.Initialize;
  Application.CreateForm(TMainForm, MainForm);
  try
    MainForm.VerifyAutoRun;
  finally
    MainForm.Free;
  end;
end;

begin
  {$IFOPT D+}
  ReportMemoryLeaksOnShutdown:=True;
  {$ENDIF}

  if not RunDemoAutomatically(SmokeTest) then
  begin
    Application.Initialize;
    Application.MainFormOnTaskbar := True;
    Application.CreateForm(TMainForm, MainForm);
    Application.Run;
  end;
end.
