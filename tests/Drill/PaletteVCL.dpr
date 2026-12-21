program PaletteVCL;

uses
  Vcl.Forms, System.SysUtils, System.IOUtils,
  PaletteFormVCL in 'PaletteFormVCL.pas' {PaletteForm};

begin
  Application.Initialize;
  try

    if SameText(ParamStr(1),'--check') then
    begin
      with TPaletteForm.Create(nil) do
      try
        Verify;
      finally
        Free;
      end;
    end
    else
    begin
      Application.MainFormOnTaskbar:=True;
      Application.CreateForm(TPaletteForm, PaletteForm);
      Application.Run;
    end;
  except
    on E:Exception do
      if SameText(ParamStr(1),'--check') then
      begin
        TFile.WriteAllText(ParamStr(0)+'.log',E.Message);
        ExitCode:=1;
      end
      else raise;
  end;
end.


