program ExplorerCheck;
{$APPTYPE CONSOLE}
uses System.SysUtils, Vcl.Forms, DrillExplorerForm;

type TCheck=class(TExplorer)
  procedure Run;
end;

procedure TCheck.Run;
var I:Integer;
  procedure Test;
  begin
    WriteLn(Sources.Text,' ',Tables.Text,' ',Dims.Text,' ',Measures.Text,' ',Target.Text);
    if (Drill=nil) or (Drill.Data.Count=0) then raise Exception.Create('empty');
    if Target.Items.Count>0 then
    begin
      Pending:=0;
      Perform($802A,0,0);
      if Drill.Level<>1 then raise Exception.Create('down');
      Change(Back);
      if Drill.Level<>0 then raise Exception.Create('up');
    end;
  end;
begin
  Test;
  Dims.ItemIndex:=Dims.Items.IndexOf('Customers.City');
  Explore(nil);
  Test;
  Dims.ItemIndex:=Dims.Items.IndexOf('ShipCity');
  Explore(nil);
  Test;
  Tables.ItemIndex:=Tables.Items.IndexOf('"Order Details"');
  AnalyzeTable(nil);
  Test;
  for I:=0 to Sources.Items.Count-1 do
  begin
    Sources.ItemIndex:=I;
    LoadSource(nil);
    Test;
  end;
end;

begin
  Application.Initialize;
  try
    with TCheck.Create(nil) do
    try Run; finally Free; end;
  except on E:Exception do
    begin WriteLn(E.Message); ExitCode:=1; end;
  end;
end.


