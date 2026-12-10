program BIGrid_Filter;

uses
  Vcl.Forms,
  BI.Demo.AutoRun in '..\..\..\..\BI.Demo.AutoRun.pas',
  Unit35 in 'Unit35.pas' {Form35};

{$R *.res}

procedure SmokeTest;
begin
  Application.Initialize;
  Application.CreateForm(TForm35, Form35);
  try
    Form35.VerifyAutoRun;
  finally
    Form35.Free;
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
    Application.CreateForm(TForm35, Form35);
    Application.Run;
  end;
end.
