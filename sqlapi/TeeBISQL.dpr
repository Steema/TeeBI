library TeeBISQL;

uses SysUtils, Classes, Math, BI.DataItem, BI.SQL.Script;

procedure Quoted(const B:TStringBuilder; const S:string);
var C:Char;
begin
  B.Append('"');
  for C in S do
    case C of
      '"','\': B.Append('\').Append(C);
      #0..#31: B.Append('\u').Append(IntToHex(Ord(C),4));
    else
      B.Append(C);
    end;
  B.Append('"');
end;

procedure Number(const B:TStringBuilder; const X:Extended);
begin
  if IsNan(X) or IsInfinite(X) then B.Append('null')
  else B.Append(FloatToStrF(X,ffGeneral,17,0,TFormatSettings.Invariant));
end;

procedure AppendResult(const B:TStringBuilder; const Data:TDataItem);
var I,J:NativeInt;
    Col:TDataItem;
begin
  if B.Length>1 then B.Append(',');
  B.Append('{"columns":[');
  for J:=0 to Data.Items.Count-1 do
  begin
    if J>0 then B.Append(',');
    Quoted(B,Data.Items[J].Name);
  end;
  B.Append('],"rows":[');
  for I:=0 to Data.Count-1 do
  begin
    if I>0 then B.Append(',');
    B.Append('[');
    for J:=0 to Data.Items.Count-1 do
    begin
      if J>0 then B.Append(',');
      Col:=Data.Items[J];
      if Col.Missing[I] then B.Append('null')
      else case Col.Kind of
        dkInt32,dkInt64: B.Append(Col.DataToString(I));
        dkSingle: Number(B,Col.SingleData[I]);
        dkDouble: Number(B,Col.DoubleData[I]);
        dkExtended: Number(B,Col.ExtendedData[I]);
        dkDateTime: Quoted(B,TSQLScript.ISOText(Col.DateTimeData[I]));
        dkBoolean: if Col.BooleanData[I] then B.Append('true') else B.Append('false');
      else
        Quoted(B,Col.DataToString(I));
      end;
    end;
    B.Append(']');
  end;
  B.Append(']}');
end;

function Run(const SQL:string):string;
var B:TStringBuilder;
begin
  B:=TStringBuilder.Create;
  try
    B.Append('[');
    TSQLScript.Execute(SQL,
      procedure(const Data:TDataItem)
      begin
        AppendResult(B,Data);
      end);
    Result:=B.Append(']').ToString;
  finally
    B.Free;
  end;
end;

function teebi_sql_exec(SQL:PAnsiChar; Output:PPAnsiChar):Integer; cdecl;
var Bytes:UTF8String;
    P:PAnsiChar;
begin
  Result:=-1;
  if Output=nil then Exit;
  Output^:=nil;
  try
    try
      if SQL=nil then raise Exception.Create('Missing SQL');
      Bytes:=UTF8String(Run(UTF8ToString(SQL)));
      Result:=0;
    except
      on E:Exception do
      begin
        Bytes:=UTF8String(E.Message);
        Result:=1;
      end;
    end;
    GetMem(P,NativeInt(Length(Bytes))+1);
    if Length(Bytes)>0 then Move(Bytes[1],P^,Length(Bytes));
    P[Length(Bytes)]:=#0;
    Output^:=P;
  except
    Result:=-1;
  end;
end;

procedure teebi_sql_free(P:Pointer); cdecl;
begin
  FreeMem(P);
end;

exports teebi_sql_exec, teebi_sql_free;

begin
  IsMultiThread:=True;
end.
