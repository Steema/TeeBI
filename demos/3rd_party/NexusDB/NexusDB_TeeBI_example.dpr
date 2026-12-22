program NexusDB_TeeBI_example;

uses
  System.StartUpCopy,
  FMX.Forms,
  Unit_NexusDB_TeeBI in 'Unit_NexusDB_TeeBI.pas' {Form3};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TForm3, Form3);
  Application.Run;
end.
