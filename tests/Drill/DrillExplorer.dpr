program DrillExplorer;

uses Vcl.Forms, DrillExplorerForm;

var Explorer:TExplorer;
begin
  Application.Initialize;
  Application.CreateForm(TExplorer,Explorer);
  Application.Run;
end.
