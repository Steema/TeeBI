program Custom_Function_Expressions;

uses
  Vcl.Forms,
  BI.Demo.AutoRun in '..\..\..\..\BI.Demo.AutoRun.pas',
  Unit_Main in 'Unit_Main.pas' {CustomFuncTest},
  BI.Expression.Custom in 'BI.Expression.Custom.pas';

{$R *.res}

procedure SmokeTest;
begin
  Application.Initialize;
  Application.CreateForm(TCustomFuncTest, CustomFuncTest);
  try
    CustomFuncTest.VerifyAutoRun;
  finally
    CustomFuncTest.Free;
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
    Application.CreateForm(TCustomFuncTest, CustomFuncTest);
    Application.Run;
  end;
end.
