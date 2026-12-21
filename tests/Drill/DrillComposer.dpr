program DrillComposer;

uses
  Vcl.Forms,
  DrillComposerForm in 'DrillComposerForm.pas' {Demo};

begin
  Application.Initialize;
  Application.CreateForm(TDemo, Demo);
  Application.Run;
end.
