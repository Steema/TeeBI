program TeeBIDrill;

uses
  Vcl.Forms, Vcl.XPMan,
  StudioForm in 'StudioForm.pas' {Studio},
  DrillCourt in 'DrillCourt.pas' {DrillCourtForm},
  CoffeeData in 'CoffeeData.pas';

begin
  Application.Initialize;
  Application.MainFormOnTaskbar:=True;
  Application.Title:='TeeBI Drill Studio';

  Application.CreateForm(TStudio,Studio);
  Application.Run;
end.
