program TeeBI_StartHere;

uses
  Vcl.Forms,
  BI.Demo.AutoRun in '..\BI.Demo.AutoRun.pas',
  Unit_StartHere in 'Unit_StartHere.pas' {MainForm},
  Unit_SampleData in 'Unit_SampleData.pas';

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
  ReportMemoryLeaksOnShutdown:=True;
  if not RunDemoAutomatically(SmokeTest) then
  begin
    Application.Initialize;
    Application.MainFormOnTaskbar := True;
    Application.CreateForm(TMainForm, MainForm);
    Application.Run;
  end;
end.
