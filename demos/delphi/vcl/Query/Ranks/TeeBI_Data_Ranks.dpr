program TeeBI_Data_Ranks;

uses
  Vcl.Forms,
  BI.Demo.AutoRun in '..\..\..\..\BI.Demo.AutoRun.pas',
  Main_Unit_Ranks in 'Main_Unit_Ranks.pas' {FormDataRank};

{$R *.res}

procedure SmokeTest;
begin
  Application.Initialize;
  Application.CreateForm(TFormDataRank, FormDataRank);
  try
    FormDataRank.VerifyAutoRun;
  finally
    FormDataRank.Free;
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
    Application.CreateForm(TFormDataRank, FormDataRank);
    Application.Run;
  end;
end.
