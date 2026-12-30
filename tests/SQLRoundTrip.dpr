program SQLRoundTrip;

{$APPTYPE CONSOLE}

uses
  BI.Tests.SQLRoundTrip;

var Passed,Failed : Integer;
    Errors : String;
begin
  RunSQLRoundTrips(Passed,Failed,Errors);
  Write(Errors);
  Writeln(Passed,' passed, ',Failed,' failed');
  if Failed<>0 then
     ExitCode:=1;
end.
