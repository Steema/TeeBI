program DrillExplorer;

uses
  Vcl.Forms,
  DrillChartForm in 'DrillChartForm.pas' {DrillForm},
  DrillExplorerForm in 'DrillExplorerForm.pas' {Explorer};

begin
  Application.Initialize;
  Application.CreateForm(TExplorer,Explorer);
  Application.Run;
end.
