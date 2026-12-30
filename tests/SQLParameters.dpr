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

procedure CheckTypes;
var Q:TSQLTemplate;
    Stamp:TDateTime;
    Seen:Boolean;
begin
  Seen:=False;
  FormatSettings.DateSeparator:='/';
  FormatSettings.ShortDateFormat:='dd/mm/yyyy';
  FormatSettings.DecimalSeparator:=',';
  Stamp:=EncodeDate(2024,2,29)+EncodeTime(13,14,15,123);
  Q:=TSQLTemplate.Create(
    'CREATE TABLE events(daystamp TIMESTAMP,active BOOLEAN,price DECIMAL(8,2),'+
    'label VARCHAR(2),i INT32,j INT64,x SINGLE,y EXTENDED);'+
    'INSERT INTO events VALUES(?,?,12.50,''abc'',1,2,3.5,4.5);'+
    'SELECT * FROM events;');
  try
    Q.Execute([VarFromDateTime(Stamp),True],
      procedure(const Data:TDataItem)
      begin
        if (Data.Count<>1) or (Data.Items[0].Kind<>dkDateTime) or
           (Abs(Data.Items[0].DateTimeData[0]-Stamp)>1E-9) or
           (Data.Items[1].Kind<>dkBoolean) or not Data.Items[1].BooleanData[0] or
           (Data.Items[2].Kind<>dkDouble) or (Data.Items[2].DoubleData[0]<>12.5) or
           (Data.Items[3].Kind<>dkText) or (Data.Items[3].TextData[0]<>'abc') or
           (Data.Items[4].Kind<>dkInt32) or (Data.Items[5].Kind<>dkInt64) or
           (Data.Items[6].Kind<>dkSingle) or (Data.Items[7].Kind<>dkExtended) then
          raise Exception.Create('Invalid SQL type mapping');
        Seen:=True;
      end);
    if not Seen then raise Exception.Create('Missing type result');
  finally
    Q.Free;
  end;
end;

begin
  try
    Check;
    CheckTypes;
    Writeln('Parameter and native type checks passed');
  except
    on E:Exception do
    begin
      Writeln(ErrOutput,E.Message);
      ExitCode:=1;
    end;
  end;
end.
