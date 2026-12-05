program TeeBI_Manual_Data;

uses
  Vcl.Forms,
  BI.Demo.AutoRun in '..\..\..\BI.Demo.AutoRun.pas',
  Unit_Manual_Data in 'Unit_Manual_Data.pas' {FormManual},
  Unit_Examples in 'Unit_Examples.pas';

{$R *.res}

procedure SmokeTest;
begin
  Application.Initialize;
  Application.CreateForm(TFormManual, FormManual);
  try
    FormManual.VerifyAutoRun;
  finally
    FormManual.Free;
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
    Application.CreateForm(TFormManual, FormManual);
    Application.Run;
  end;
end.
