program TeeBI_Speed;

uses
  //FastMM5,
  //nxReplacementMemoryManager,
  Vcl.Forms,
  BI.Demo.AutoRun in '..\..\..\BI.Demo.AutoRun.pas',
  MainForm in 'MainForm.pas' {FormSpeed},
  BI.Tests.Speed in '..\..\..\..\tests\BI.Tests.Speed.pas';

{$R *.res}

procedure SmokeTest;
begin
  Application.Initialize;
  Application.CreateForm(TFormSpeed, FormSpeed);
  try
    FormSpeed.VerifyAutoRun;
  finally
    FormSpeed.Free;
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
    Application.CreateForm(TFormSpeed, FormSpeed);
    Application.Run;
  end;
end.
