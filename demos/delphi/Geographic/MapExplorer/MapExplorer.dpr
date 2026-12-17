program MapExplorer;

uses
  Vcl.Forms,
  MapExplorerForm in 'MapExplorerForm.pas' {Explorer};

begin
  Application.Initialize;
  Application.MainFormOnTaskbar:=True;
  Application.CreateForm(TExplorer, Explorer);
  Application.Run;
end.
