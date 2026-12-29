program SQLParameters;
{$APPTYPE CONSOLE}
uses SysUtils, Variants, BI.DataItem, BI.SQL, BI.SQL.Script;

procedure Check;
var Q:TSQLTemplate;
    Seen:Integer;
    Expected:String;
begin
  Seen:=0;
  Q:=TSQLTemplate.Create(
    'CREATE TABLE labels(id INT, label TEXT, v REAL, extra INT);'+
    'INSERT INTO labels VALUES(?1,?,?3,?4); /* ?5 */'+
    'SELECT label,v,extra FROM labels WHERE id=?1 AND label<>''?''; -- ?');
  try
    Expected:='O''Brien; ?';
    Q.Execute([7,Expected,1.25,Null],
      procedure(const Data:TDataItem)
      begin
        if (Data.Count<>1) or (Data.Items[0].TextData[0]<>Expected) or
           (Data.Items[1].DoubleData[0]<>1.25) or not Data.Items[2].Missing[0] then
           raise Exception.Create('Invalid first binding');
        Inc(Seen);
      end);
    Q.Execute([8,'second',2.5,9],
      procedure(const Data:TDataItem)
      begin
        if (Data.Count<>1) or (Data.Items[0].TextData[0]<>'second') or
           (Data.Items[2].Int64Data[0]<>9) then raise Exception.Create('Invalid second binding');
        Inc(Seen);
      end);
    try
      Q.Bind([1]);
      raise Exception.Create('Missing arguments accepted');
    except
      on E:ESQLParser do Inc(Seen);
    end;
    if Seen<>3 then raise Exception.Create('Missing result');
  finally
    Q.Free;
  end;
end;

begin
  try
    Check;
    Writeln('Parameter checks passed');
  except
    on E:Exception do
    begin
      Writeln(ErrOutput,E.Message);
      ExitCode:=1;
    end;
  end;
end.
