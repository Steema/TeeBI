program BI_Convert_DateTime_Example;

uses
  Vcl.Forms,
  BI.Demo.AutoRun in '..\..\..\..\BI.Demo.AutoRun.pas',
  Unit_ConvertDateTime in 'Unit_ConvertDateTime.pas' {FormDateTimeConvert};

{$R *.res}

procedure SmokeTest;
begin
  Application.Initialize;
  Application.CreateForm(TFormDateTimeConvert, FormDateTimeConvert);
  try
    FormDateTimeConvert.VerifyAutoRun;
  finally
    FormDateTimeConvert.Free;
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
    Application.CreateForm(TFormDateTimeConvert, FormDateTimeConvert);
    Application.Run;
  end;
end.
