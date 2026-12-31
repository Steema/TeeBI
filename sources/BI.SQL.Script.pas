unit BI.SQL.Script;

interface

uses BI.DataItem, BI.Arrays, BI.SQL;

type
  // Results are valid only during the callback. Run retains tables until Destroy.
  TSQLResultProc={$IFNDEF FPC}reference to{$ENDIF} procedure(const Data:TDataItem)
                 {$IFDEF FPC}of object{$ENDIF};

  // Compile placeholder positions once. The engine parses each bound script.
  TSQLTemplate=class
  private
    Parts:array of String;
    Slots:array of Integer;
    ParamCount:Integer;
  public
    constructor Create(const Text:String);
    function Bind(const Params:array of Variant):String;
    procedure Execute(const Params:array of Variant; const Output:TSQLResultProc=nil);
  end;

  TSQLScript=class
  private
    Tables,Imports,Files,FJoined:TDataItem;
    FLocalOnly:Boolean;
    SQL,Token:String;
    P,Start:Integer;
    procedure Resolve(const Name:String; out Data:TDataItem);
    procedure Next;
    function Accept(const S:String):Boolean;
    procedure Expect(const S:String);
    function Identifier:String;
    function NewName(const Parent:TDataItem):String;
    function FindTable:TDataItem;
    function ColumnType:TDataKind;
    procedure EndStatement;
    procedure CreateTable;
    procedure CreateIndex;
    procedure AlterTable;
    procedure InsertRows(const Replace:Boolean);
    function JoinSQL(const First,FromPos:Integer):String;
    function SelectRows:TDataItem;
    function WhereRows(const Table:TDataItem):TNativeIntArray;
    procedure UpdateRows;
    procedure DeleteRows;
    procedure Statement(const Output:TSQLResultProc);
  public
    constructor Create;
    property LocalOnly:Boolean read FLocalOnly write FLocalOnly;
    destructor Destroy; override;
    procedure Run(const Text:String; const Output:TSQLResultProc=nil);
    function QueryJSON(const Text:String):String;
    function QueryText(const Text,FormatName:String):String;
    procedure ExportFile(const Text,FileName:String);
    procedure ImportFile(const Name,FileName:String);
    class function ISOText(const Value:TDateTime):String; static;
    class procedure Execute(const Text:String; const Output:TSQLResultProc=nil); static;
    class procedure ExecuteFile(const FileName:String; const Output:TSQLResultProc=nil); static;
  end;

implementation

uses BI.Persist, BI.CSV, BI.JSON, BI.Markdown, BI.XMLData, {$IFNDEF TEEBI_HEADLESS}BI.Html,{$ENDIF}
     {$IFNDEF FPC}BI.GIS, BI.Excel.XLSX, System.IOUtils,{$ENDIF}
     SysUtils, Classes, Variants, Generics.Collections, BI.DataSource, BI.Expressions, BI.Expression;

type
  TFilterCursor=class(TDataCursor);
  TScriptValue=class(TDataItemExpression);

  TScriptIndex=record
    Name:String;
    Column:TDataItem;
    Order:TNativeIntArray;
    procedure Build;
    function Bound(const Value:Int64; const After:Boolean):TInteger;
  end;

  TScriptTable=class(TIndexedTable)
    KeyColumn:TDataItem;
    Keys:TDictionary<String,Integer>;
    Indexes:array of TScriptIndex;
    procedure InvalidateIndexes(const Column:TDataItem=nil);
    procedure AddIndex(const Name:String; const Column:TDataItem);
    function IntegerRows(const Column:TDataItem; const Lower,Upper:Int64;
                         out Rows:TNativeIntArray):Boolean; override;
    procedure RebuildKeys;
    destructor Destroy; override;
  end;

procedure TScriptIndex.Build;
var Sorter:TSortItems;
begin
  Sorter.Add(Column);
  Order:=Sorter.Sort(Column.Parent);
end;

// Missing values sort first. Use an upper bound without adding one to High(Int64).
function TScriptIndex.Bound(const Value:Int64; const After:Boolean):TInteger;
var L,R,M,Row:TInteger;
    V:Int64;
begin
  L:=0;
  R:=Length(Order);
  while L<R do
  begin
    M:=L+(R-L) div 2;
    Row:=Order[M];
    V:=Column.Int64Data[Row];
    if Column.Missing[Row] or (V<Value) or (After and (V=Value)) then L:=M+1
    else R:=M;
  end;
  result:=L;
end;

procedure TScriptTable.AddIndex(const Name:String; const Column:TDataItem);
var N:Integer;
begin
  N:=Length(Indexes);
  SetLength(Indexes,N+1);
  Indexes[N].Name:=Name;
  Indexes[N].Column:=Column;
  Indexes[N].Build;
end;

procedure TScriptTable.InvalidateIndexes(const Column:TDataItem);
var I:Integer;
begin
  for I:=0 to High(Indexes) do
    if (Column=nil) or (Indexes[I].Column=Column) then Indexes[I].Order:=nil;
end;

function TScriptTable.IntegerRows(const Column:TDataItem; const Lower,Upper:Int64;
                                   out Rows:TNativeIntArray):Boolean;
var I,Row:Integer;
    First,N:TInteger;
begin
  Rows:=nil;
  if Lower>Upper then Exit(True);
  if (Column=KeyColumn) and (Lower=Upper) then
  begin
    if Keys.TryGetValue(IntToStr(Lower),Row) then
    begin
      SetLength(Rows,1);
      Rows[0]:=Row;
    end;
    Exit(True);
  end;

  I:=0;
  while (I<Length(Indexes)) and (Indexes[I].Column<>Column) do Inc(I);
  if I=Length(Indexes) then
  begin
    if Column<>KeyColumn then Exit(False);
    // Primary key equality uses the dictionary. Build order only for ranges.
    AddIndex('',Column);
  end;
  if Count=0 then Exit(True);
  if Indexes[I].Order=nil then Indexes[I].Build;
  First:=Indexes[I].Bound(Lower,False);
  N:=Indexes[I].Bound(Upper,True)-First;
  // Broad ranges are cheaper to scan than to reorder by source position.
  if N>Count div 4 then Exit(False);
  Rows:=Copy(Indexes[I].Order,First,N);
  if N>1 then Rows.Sort(True);
  result:=True;
end;

procedure TSQLScript.CreateIndex;
var Name,Field:String;
    Table:TScriptTable;
    Column:TDataItem;
    I,J:Integer;
begin
  Name:=NewName(Tables);
  for I:=0 to Tables.Items.Count-1 do
  begin
    Table:=TScriptTable(Tables.Items[I]);
    for J:=0 to High(Table.Indexes) do
      if SameText(Name,Table.Indexes[J].Name) then raise ESQLParser.Create('Duplicate index '+Name);
  end;
  Expect('ON');
  Table:=TScriptTable(FindTable);
  Expect('(');
  Field:=Identifier;
  Column:=Table.Items.Find(Field);
  if Column=nil then raise ESQLParser.Create('Unknown column '+Field);
  if Column.Kind<>dkInt64 then raise ESQLParser.Create('Expected an integer index column');
  Expect(')');
  EndStatement;
  Table.AddIndex(Name,Column);
end;

destructor TScriptTable.Destroy;
begin
  Keys.Free;
  inherited;
end;

procedure TScriptTable.RebuildKeys;
var I:Integer;
begin
  InvalidateIndexes;
  if KeyColumn=nil then Exit;
  Keys.Clear;
  for I:=0 to Count-1 do Keys.Add(KeyColumn.DataToString(I),I);
end;


constructor TSQLTemplate.Create(const Text:String);
var Parser:TSQLScript;
    First,N,Slot:Integer;
begin
  inherited Create;
  Parser:=TSQLScript.Create;
  try
    Parser.SQL:=Text;
    Parser.P:=1;
    First:=1;
    repeat
      Parser.Next;
      if Parser.Token='' then Break;
      if Parser.Token[1]='?' then
      begin
        if Parser.Token='?' then Slot:=ParamCount+1
        else if not TryStrToInt(Copy(Parser.Token,2,Length(Parser.Token)),Slot) or (Slot<1) then
          raise ESQLParser.Create('Invalid parameter '+Parser.Token);
        if Slot>ParamCount then ParamCount:=Slot;
        N:=Length(Slots);
        SetLength(Slots,N+1);
        SetLength(Parts,N+1);
        Slots[N]:=Slot-1;
        Parts[N]:=Copy(Text,First,Parser.Start-First);
        First:=Parser.P;
      end;
    until False;
    SetLength(Parts,Length(Slots)+1);
    Parts[High(Parts)]:=Copy(Text,First,Length(Text));
  finally
    Parser.Free;
  end;
end;

function TSQLTemplate.Bind(const Params:array of Variant):String;
var I:Integer;
    Literals:array of String;
    Format:TFormatSettings;
    Buffer:TStringBuilder;
begin
  if Length(Params)<>ParamCount then raise ESQLParser.Create('SQL parameter count mismatch');
  Format:={$IFDEF FPC}DefaultFormatSettings{$ELSE}TFormatSettings.Create{$ENDIF};
  Format.DecimalSeparator:='.';
  SetLength(Literals,ParamCount);
  for I:=0 to High(Params) do
    if VarIsNull(Params[I]) then Literals[I]:='NULL'
    else if VarIsStr(Params[I]) then Literals[I]:=QuotedStr(VarToStr(Params[I]))
    else if VarType(Params[I])=varDate then
       Literals[I]:=QuotedStr(TSQLScript.ISOText(VarToDateTime(Params[I])))
    else if VarType(Params[I])=varBoolean then
       Literals[I]:=BoolToStr(Boolean(Params[I]),True)
    else if VarIsOrdinal(Params[I]) then
       Literals[I]:=VarToStr(Params[I])
    else if VarType(Params[I]) in [varSingle,varDouble,varCurrency] then
       Literals[I]:=FloatToStrF(Double(Params[I]),ffGeneral,17,0,Format)
    else raise ESQLParser.Create('Unsupported SQL parameter type '+IntToStr(VarType(Params[I])));

  Buffer:=TStringBuilder.Create;
  try
    for I:=0 to High(Slots) do
    begin
      Buffer.Append(Parts[I]);
      // Keep adjacent minus signs from starting a line comment.
      Buffer.Append(' ');
      Buffer.Append(Literals[Slots[I]]);
      Buffer.Append(' ');
    end;
    Buffer.Append(Parts[High(Parts)]);
    Result:=Buffer.ToString;
  finally
    Buffer.Free;
  end;
end;

procedure TSQLTemplate.Execute(const Params:array of Variant; const Output:TSQLResultProc);
begin
  TSQLScript.Execute(Bind(Params),Output);
end;

procedure TSQLScript.Next;
var Quote:Char;
    First,I:Integer;
begin
  while P<=Length(SQL) do
    if SQL[P]<=' ' then
       Inc(P)
    else if Copy(SQL,P,2)='--' then
    begin
      while (P<=Length(SQL)) and not CharInSet(SQL[P],[#10,#13]) do
      begin
        SQL[P]:=' ';
        Inc(P);
      end;
    end
    else if Copy(SQL,P,2)='/*' then
    begin
      First:=P;
      P:=Pos('*/',SQL,P+2);
      if P=0 then raise ESQLParser.Create('Unterminated comment');
      Inc(P,2);
      for I:=First to P-1 do SQL[I]:=' ';
    end
    else Break;

  Start:=P;
  Token:='';
  if P>Length(SQL) then Exit;
  Quote:=SQL[P];
  Inc(P);
  if CharInSet(Quote,['''','"','`','[']) then
  begin
    if Quote='[' then Quote:=']';
    repeat
      while (P<=Length(SQL)) and (SQL[P]<>Quote) do Inc(P);
      if P>Length(SQL) then raise ESQLParser.Create('Unterminated quoted token');
      Inc(P);
      if (P>Length(SQL)) or (SQL[P]<>Quote) then Break;
      Inc(P);
    until False;
  end
  else if Quote='?' then
  begin
    while (P<=Length(SQL)) and CharInSet(SQL[P],['0'..'9']) do Inc(P);
  end
  else if not CharInSet(Quote,['(',')',',',';','=']) then
    while (P<=Length(SQL)) and (SQL[P]>' ') and
          not CharInSet(SQL[P],['?', '(',')',',',';','=','''','"','`','[']) and
          (Copy(SQL,P,2)<>'--') and (Copy(SQL,P,2)<>'/*') do Inc(P);
  Token:=Copy(SQL,Start,P-Start);
end;

function TSQLScript.Accept(const S:String):Boolean;
begin
  Result:=SameText(Token,S);
  if Result then Next;
end;

procedure TSQLScript.Expect(const S:String);
begin
  if not Accept(S) then raise ESQLParser.Create('Expected '+S+', found '+Token);
end;

function TSQLScript.Identifier:String;
var I:Integer;
begin
  if Token='' then raise ESQLParser.Create('Expected identifier');
  for I:=1 to Length(Token) do
    if not (CharInSet(Token[I],['a'..'z','A'..'Z','_']) or
            ((I>1) and CharInSet(Token[I],['0'..'9']))) then
       raise ESQLParser.Create('Invalid identifier '+Token);
  Result:=Token;
  Next;
end;

function TSQLScript.NewName(const Parent:TDataItem):String;
begin
  Result:=Identifier;
  if Parent.Items.Find(Result)<>nil then raise ESQLParser.Create('Duplicate name '+Result);
end;

function TSQLScript.FindTable:TDataItem;
var Name:String;
begin
  Name:=Identifier;
  Result:=Tables.Items.Find(Name);
  if Result=nil then raise ESQLParser.Create('Unknown table '+Name);
end;

class function TSQLScript.ISOText(const Value:TDateTime):String;
begin
  Result:=TBIJSONExport.ISOText(Value);
end;

// Parse fixed-width dates and times without consulting regional settings.
function SQLDateTime(const S:String):TDateTime;
var D,T:TDateTime;
    P,Ms,Digits:Integer;

  function Number(const Start,Count:Integer):Word;
  var I:Integer;
  begin
    Result:=0;
    for I:=Start to Start+Count-1 do
      if (I>Length(S)) or not CharInSet(S[I],['0'..'9']) then
         raise ESQLParser.Create('Invalid ISO date or time')
      else Result:=Result*10+Ord(S[I])-Ord('0');
  end;

begin
  D:=0;
  P:=1;
  if (Length(S)>=10) and (S[5]='-') and (S[8]='-') then
  begin
    if not TryEncodeDate(Number(1,4),Number(6,2),Number(9,2),D) then
       raise ESQLParser.Create('Invalid ISO date');
    if Length(S)=10 then Exit(D);
    if not CharInSet(S[11],['T',' ']) then raise ESQLParser.Create('Expected ISO timestamp');
    P:=12;
  end;

  if (Length(S)<P+7) or (S[P+2]<>':') or (S[P+5]<>':') then
     raise ESQLParser.Create('Expected ISO date or time');
  Ms:=0;
  if Length(S)>P+7 then
  begin
    Digits:=Length(S)-P-8;
    if (S[P+8]<>'.') or (Digits<1) or (Digits>3) then
       raise ESQLParser.Create('Expected one to three fractional digits');
    Ms:=Number(P+9,Digits);
    while Digits<3 do
    begin
      Ms:=Ms*10;
      Inc(Digits);
    end;
  end;
  if not TryEncodeTime(Number(P,2),Number(P+3,2),Number(P+6,2),Ms,T) then
     raise ESQLParser.Create('Invalid ISO time');
  if D<0 then Result:=D-T else Result:=D+T;
end;

function SQLBoolean(const Value:Variant):Boolean;
var S:String;
begin
  if VarType(Value)=varBoolean then Exit(Boolean(Value));
  S:=VarToStr(Value);
  if SameText(S,'TRUE') or (S='1') then Exit(True);
  if SameText(S,'FALSE') or (S='0') then Exit(False);
  raise ESQLParser.Create('Expected TRUE, FALSE, 1 or 0');
end;

function TSQLScript.ColumnType:TDataKind;
var Precision,Scale:Integer;
begin
  if Accept('INT32') then Exit(dkInt32);
  if Accept('SINGLE') then Exit(dkSingle);
  if Accept('EXTENDED') then Exit(dkExtended);
  if Accept('INTEGER') or Accept('INT') or Accept('INT64') or Accept('BIGINT') then Exit(dkInt64);
  if Accept('REAL') or Accept('DOUBLE') or Accept('FLOAT') then Exit(dkDouble);
  if Accept('TEXT') then Exit(dkText);
  if Accept('DATE') or Accept('DATETIME') or Accept('TIMESTAMP') or Accept('TIME') then
     Exit(dkDateTime);
  if Accept('BOOLEAN') or Accept('BOOL') then Exit(dkBoolean);
  if Accept('CHAR') or Accept('VARCHAR') then Result:=dkText
  else if Accept('NUMERIC') or Accept('DECIMAL') then Result:=dkDouble
  else raise ESQLParser.Create('Unsupported column type '+Token);

  // Length and precision are declaration metadata, not storage constraints.
  if Accept('(') then
  begin
    if not TryStrToInt(Token,Precision) or (Precision<1) then
       raise ESQLParser.Create('Expected positive length or precision');
    Next;
    if (Result=dkDouble) and Accept(',') then
    begin
      if not TryStrToInt(Token,Scale) or (Scale<0) or (Scale>Precision) then
         raise ESQLParser.Create('Invalid decimal scale');
      Next;
    end;
    Expect(')');
  end;
end;

procedure TSQLScript.EndStatement;
begin
  if (Token<>'') and (Token<>';') then raise ESQLParser.Create('Unexpected '+Token);
end;

procedure TSQLScript.CreateTable;
var Table:TScriptTable;
    Column:TDataItem;
    Name:String;
begin
  Expect('TABLE');
  Table:=TScriptTable.Create(True);
  try
    Table.Name:=NewName(Tables);
    if Imports.Items.Find(Table.Name)<>nil then
       raise ESQLParser.Create('Duplicate name '+Table.Name);
    Expect('(');
    repeat
      Name:=NewName(Table);
      Column:=Table.Items.Add(Name,ColumnType);
      if Accept('PRIMARY') then
      begin
        Expect('KEY');
        if Table.KeyColumn<>nil then raise ESQLParser.Create('Multiple primary keys');
        if not (Column.Kind in [dkInt64,dkText]) then raise ESQLParser.Create('Expected INTEGER or TEXT key');
        Table.KeyColumn:=Column;
        Table.Keys:=TDictionary<String,Integer>.Create;
      end;
    until not Accept(',');
    Expect(')');
    EndStatement;
    Tables.Items.Add(Table);
  except
    Table.Free;
    raise;
  end;
end;

procedure TSQLScript.AlterTable;
var Table,Column:TDataItem;
    Name:String;
    Kind:TDataKind;
    I:Integer;
begin
  Expect('TABLE');
  Table:=FindTable;
  if Accept('RENAME') then
  begin
    Expect('TO');
    Name:=NewName(Tables);
    EndStatement;
    Table.Name:=Name;
    Exit;
  end;
  Expect('ADD');
  Accept('COLUMN');
  Name:=NewName(Table);
  Kind:=ColumnType;
  EndStatement;
  Column:=Table.Items.Add(Name,Kind);
  Column.Resize(Table.Count);
  for I:=Table.Count-1 downto 0 do Column.Missing[I]:=True;
end;

procedure TSQLScript.InsertRows(const Replace:Boolean);
var Table:TScriptTable;
    Source:TDataItem;
    Row,KeyIndex:Integer;
    Values:array of Variant;
    Missing:array of Boolean;
    Columns:array of Integer;
    Name:String;
    I,J,Count:Integer;
    N:Int64;
    D:Double;
    Format:TFormatSettings;

  procedure SaveRow;
  var K,Existing:Integer;
      Key:String;
  begin
    for K:=0 to High(Values) do
      if Missing[K] then
        if Table.Items[K].Kind=dkText then Values[K]:='' else Values[K]:=0;
    if Table.KeyColumn<>nil then
    begin
      if Missing[KeyIndex] then raise ESQLParser.Create('Expected explicit primary key');
      if Table.KeyColumn.Kind=dkInt64 then Key:=IntToStr(Int64(Values[KeyIndex]))
      else Key:=VarToStr(Values[KeyIndex]);
      if Table.Keys.TryGetValue(Key,Existing) then
      begin
        if not Replace then raise ESQLParser.Create('Duplicate primary key');
        Table.Delete(Existing);
        Table.RebuildKeys;
      end;
      Table.Keys.Add(Key,Table.Count);
    end;
    Table.InvalidateIndexes;
    Table.Append(Values);
    for K:=0 to High(Values) do
      if Missing[K] then Table.Items[K].Missing[Table.Count-1]:=True;
  end;

begin
  Expect('INTO');
  Table:=TScriptTable(FindTable);
  KeyIndex:=-1;
  if Table.KeyColumn<>nil then KeyIndex:=Table.Items.IndexOf(Table.KeyColumn.Name);
  SetLength(Columns,Table.Items.Count);
  Count:=0;
  if Accept('(') then
  begin
    repeat
      Name:=Identifier;
      I:=Table.Items.IndexOf(Name);
      if I<0 then raise ESQLParser.Create('Unknown column '+Name);
      for J:=0 to Count-1 do
        if Columns[J]=I then raise ESQLParser.Create('Duplicate column '+Name);
      Columns[Count]:=I;
      Inc(Count);
    until not Accept(',');
    Expect(')');
  end
  else
  begin
    Count:=Length(Columns);
    for I:=0 to Count-1 do Columns[I]:=I;
  end;
  Format:={$IFDEF FPC}DefaultFormatSettings{$ELSE}TFormatSettings.Create{$ENDIF};
  Format.DecimalSeparator:='.';
  SetLength(Values,Table.Items.Count);
  SetLength(Missing,Length(Values));
  // Omitted columns remain NULL for every row of the VALUES list.
  for I:=0 to High(Values) do Missing[I]:=True;
  if SameText(Token,'SELECT') then
  begin
    // Materialize the source before appending, including self-inserts.
    Source:=SelectRows;
    try
      if Source.Items.Count<>Count then raise ESQLParser.Create('INSERT column count mismatch');
      for Row:=0 to Source.Count-1 do
      begin
        for J:=0 to Count-1 do
        begin
          I:=Columns[J];
          Missing[I]:=Source.Items[J].Missing[Row];
          if not Missing[I] then
          begin
            Values[I]:=TScriptValue.ValueOf(Source.Items[J],Row);
            case Table.Items[I].Kind of
              dkDateTime: if VarIsStr(Values[I]) then Values[I]:=SQLDateTime(Values[I]);
              dkBoolean: Values[I]:=SQLBoolean(Values[I]);
            end;
          end;
        end;
        SaveRow;
      end;
    finally
      Source.Free;
    end;
    Exit;
  end;
  Expect('VALUES');
  repeat
    Expect('(');
    for J:=0 to Count-1 do
    begin
      if J>0 then Expect(',');
      I:=Columns[J];
      Missing[I]:=Accept('NULL');
      if Missing[I] then Continue;
      case Table.Items[I].Kind of
        dkInt32,dkInt64: if TryStrToInt64(Token,N) and ((Table.Items[I].Kind=dkInt64) or
                         ((N>=Low(Integer)) and (N<=High(Integer)))) then Values[I]:=N
                 else raise ESQLParser.Create('Expected integer');
        dkSingle,dkDouble,dkExtended: if TryStrToFloat(Token,D,Format) then Values[I]:=D
                  else raise ESQLParser.Create('Expected number');
        dkBoolean: Values[I]:=SQLBoolean(Token);
        dkDateTime: if Copy(Token,1,1)='''' then
                       Values[I]:=SQLDateTime(AnsiDequotedStr(Token,''''))
                    else raise ESQLParser.Create('Expected quoted ISO date or time');
        dkText: if Copy(Token,1,1)='''' then Values[I]:=AnsiDequotedStr(Token,'''')
                else raise ESQLParser.Create('Expected quoted text');
      end;
      Next;
    end;
    Expect(')');
    SaveRow;
  until not Accept(',');
  EndStatement;
end;

function TSQLScript.WhereRows(const Table:TDataItem):TNativeIntArray;
var Cursor:TFilterCursor;
    First:Integer;
    Filter:TExpression;
begin
  First:=Start;
  while (Token<>'') and (Token<>';') do Next;
  if First=Start then raise ESQLParser.Create('Expected WHERE condition');
  Cursor:=TFilterCursor.Create(nil);
  try
    Cursor.Data:=Table;
    Filter:=TDataFilter.FromString(Table,TSQLParser.FilterExpression(Trim(Copy(SQL,First,Start-First))),nil);
    if Filter=nil then raise ESQLParser.Create('Invalid WHERE condition');
    Cursor.SetDirectFilter(Filter);
    Cursor.ApplyFilter;
    Result:=Cursor.Index;
  finally
    Cursor.Free;
  end;
end;

procedure TSQLScript.UpdateRows;
type
  TAssignment=record
    Column:TDataItem;
    Expr:TExpression;
    Value:Variant;
  end;
var Table,Column:TDataItem;
    Changes:array of TAssignment;
    Rows:TNativeIntArray;
    Hops:TDataHops;
    Name,Formula:String;
    First,Depth,I,N,Row,Count:Integer;
    Filtered:Boolean;
begin
  Table:=FindTable;
  Expect('SET');
  Hops:=TDataHops.Create;
  try
    Hops.Main:=Table;
    repeat
      Name:=Identifier;
      Column:=Table.Items.Find(Name);
      if Column=nil then raise ESQLParser.Create('Unknown column '+Name);
      if Column=TScriptTable(Table).KeyColumn then
         raise ESQLParser.Create('Updating primary keys is unsupported');
      Expect('=');
      First:=Start;
      Depth:=0;
      while (Token<>'') and (Token<>';') do
      begin
        if (Depth=0) and ((Token=',') or SameText(Token,'WHERE')) then Break;
        if Token='(' then Inc(Depth)
        else if Token=')' then Dec(Depth);
        if Depth<0 then Break;
        Next;
      end;
      if (Depth<>0) or (First=Start) then raise ESQLParser.Create('Invalid SET expression');
      Formula:=Trim(Copy(SQL,First,Start-First));
      N:=Length(Changes);
      SetLength(Changes,N+1);
      Changes[N].Column:=Column;
      Changes[N].Expr:=TDataExpression.FromString(Table,TSQLParser.FilterExpression(Formula));
      if Changes[N].Expr=nil then raise ESQLParser.Create('Invalid SET expression');
      Hops.Add(Changes[N].Expr,False);
    until not Accept(',');
    Filtered:=Accept('WHERE');
    if Filtered then
    begin
      Rows:=WhereRows(Table);
      Count:=Length(Rows);
    end
    else Count:=Table.Count;
    EndStatement;
    Hops.Init;
    for I:=0 to High(Changes) do TScriptTable(Table).InvalidateIndexes(Changes[I].Column);
    for N:=0 to Count-1 do
    begin
      if Filtered then Row:=Rows[N] else Row:=N;
      Hops.Invalidate(Row);
      // All right-hand sides see the same original row, even for swaps.
      for I:=0 to High(Changes) do Changes[I].Value:=Changes[I].Expr.Value;
      for I:=0 to High(Changes) do
      begin
        Column:=Changes[I].Column;
        Column.Missing[Row]:=VarIsNull(Changes[I].Value);
        if not Column.Missing[Row] then
          case Column.Kind of
            dkInt32: Column.Int32Data[Row]:=Changes[I].Value;
            dkSingle: Column.SingleData[Row]:=Changes[I].Value;
            dkExtended: Column.ExtendedData[Row]:=Changes[I].Value;
            dkInt64: Column.Int64Data[Row]:=Changes[I].Value;
            dkDouble: Column.DoubleData[Row]:=Changes[I].Value;
            dkText: Column.TextData[Row]:=Changes[I].Value;
            dkBoolean: Column.BooleanData[Row]:=SQLBoolean(Changes[I].Value);
            dkDateTime: if VarIsStr(Changes[I].Value) then
                           Column.DateTimeData[Row]:=SQLDateTime(Changes[I].Value)
                        else Column.DateTimeData[Row]:=Changes[I].Value;
          end;
      end;
    end;
  finally
    for I:=0 to High(Changes) do Changes[I].Expr.Free;
    Hops.Free;
  end;
end;

procedure TSQLScript.DeleteRows;
var Table:TDataItem;
    Rows:TNativeIntArray;
    I,J,Dest,Match:Integer;
begin
  Expect('FROM');
  Table:=FindTable;
  if not Accept('WHERE') then
  begin
    EndStatement;
    Table.Resize(0);
    TScriptTable(Table).RebuildKeys;
    Exit;
  end;
  Rows:=WhereRows(Table);
  // The filter returns ascending row indices. Compact survivors in one pass.
  if Length(Rows)=0 then Exit;
  Dest:=Rows[0];
  Match:=1;
  for I:=Dest+1 to Table.Count-1 do
    if (Match<Length(Rows)) and (Rows[Match]=I) then
       Inc(Match)
    else
    begin
      for J:=0 to Table.Items.Count-1 do
        Table.Items[J].CopyFrom(Dest,Table.Items[J],I);
      Inc(Dest);
    end;
  Table.Delete(Dest,Table.Count-Dest);
  TScriptTable(Table).RebuildKeys;
end;

{$I BI.SQL.Script.Join.inc}

function TSQLScript.SelectRows:TDataItem;
var First,Depth,FromPos:Integer;
    Text:String;
begin
  First:=Start;
  Expect('SELECT');
  Depth:=0;
  FromPos:=0;
  while (Token<>'') and (Token<>';') do
  begin
    if Token='(' then Inc(Depth)
    else if Token=')' then Dec(Depth)
    else if Depth=0 then
      if SameText(Token,'FROM') then FromPos:=Start
      else if (FromPos>0) and SameText(Token,'JOIN') then Break;
    Next;
  end;
  if SameText(Token,'JOIN') then Text:=JoinSQL(First,FromPos)
  else Text:=Trim(Copy(SQL,First,Start-First));
  Result:=TBISQL.From(Tables,Text,Resolve);
  if Result=nil then raise ESQLParser.Create('Invalid SELECT');
  try
    Result.Load(Result.AsTable);
  except
    Result.Free;
    raise;
  end;
end;

procedure TSQLScript.Statement(const Output:TSQLResultProc);
var Data:TDataItem;
begin
  if Accept('CREATE') then
  begin
    if Accept('INDEX') then CreateIndex else CreateTable;
  end
  else if Accept('ALTER') then AlterTable
  else if Accept('INSERT') then
  begin
    if Accept('OR') then
    begin
      Expect('REPLACE');
      InsertRows(True);
    end
    else InsertRows(False);
  end
  else if Accept('REPLACE') then InsertRows(True)
  else if Accept('UPDATE') then UpdateRows
  else if Accept('DELETE') then DeleteRows
  else if SameText(Token,'SELECT') then
  begin
    Data:=SelectRows;
    try
      if Assigned(Output) then Output(Data);
    finally
      Data.Free;
    end;
  end
  else raise ESQLParser.Create('Unsupported statement '+Token);
end;

constructor TSQLScript.Create;
begin
  inherited;
  Tables:=TDataItem.Create;
  Imports:=TDataItem.Create;
end;

destructor TSQLScript.Destroy;
begin
  Imports.Free;
  Tables.Free;
  inherited;
end;

function ReadTable(const FileName:String):TDataItem;
var Ext:String;
    Root:TDataItem;
    Reader:TBIFileSourceClass;
begin
  if not FileExists(FileName) then
     raise ESQLParser.Create('File not found: '+FileName);
  Ext:=ExtractFileExt(FileName);
  if SameText(Ext,TDataItemPersistence.Extension) then
     Result:=TDataItemPersistence.Load(FileName)
  else if SameText(Ext,TPersistence.Extension) then
  begin
    Result:=TPersistence.Load(FileName);
    try
      if Result=nil then raise ESQLParser.Create('Cannot load schema '+FileName);
      TDataPersistence.Load(ChangeFileExt(FileName,TDataPersistence.Extension),Result,False);
    except
      Result.Free;
      raise;
    end;
  end
  else
  begin
    // Only tabular readers. Never run a .sql file as a data source.
    Reader:=TBIFileImporters.GuessExtension(Ext);
    if not ((Reader=TBICSV) or (Reader=TBIJSON) or (Reader=TBIXML) or
            (Reader=TBIMarkdown) {$IFNDEF TEEBI_HEADLESS}or (Reader=TBIHTML){$ENDIF}
            {$IFNDEF FPC}or (Reader=TBIGeoJSON) or (Reader=TBIExcelXLSX){$ENDIF}) then
       raise ESQLParser.Create('Unsupported file type: '+Ext);
    if Reader=TBIXML then Result:=TBIXML.FromTableFile(FileName)
    else Result:=Reader.FromFile(FileName);
  end;
  if Result=nil then raise ESQLParser.Create('Cannot read '+FileName);
  if not Result.AsTable then
  begin
    Root:=Result;
    try
      if (Root.Items.Count<>1) or not Root.Items[0].AsTable then
         raise ESQLParser.Create('Expected a single table: '+FileName);
      Result:=Root.Items[0];
      Root.Items.Delete(Result);
    finally
      Root.Free;
    end;
  end;
end;

procedure TSQLScript.ImportFile(const Name,FileName:String);
var Data:TDataItem;
begin
  if Name='' then raise ESQLParser.Create('Missing table name');
  if (Tables.Items.Find(Name)<>nil) or (Imports.Items.Find(Name)<>nil) then
     raise ESQLParser.Create('Duplicate name '+Name);
  Data:=ReadTable(FileName);
  try
    Data.Name:=Name;
    Imports.Items.Add(Data);
  except
    Data.Free;
    raise;
  end;
end;

procedure TSQLScript.Resolve(const Name:String; out Data:TDataItem);
begin
  if (Length(Name)>=2) and (Name[1]='''') and (Name[Length(Name)]='''') then
  begin
    Data:=ReadTable(AnsiDequotedStr(Name,''''));
    if Files=nil then Files:=TDataItem.Create;
    Files.Items.Add(Data);
  end
  else
  begin
    if (FJoined<>nil) and SameText(Name,FJoined.Name) then Data:=FJoined
    else Data:=Imports.Items.Find(Name);
    if FLocalOnly and (Data=nil) and (Copy(Name,1,1)<>'(') and
       (Tables.Items.Find(Name)=nil) then
       raise ESQLParser.Create('Unknown table or unsupported source: '+Name);
  end;
end;

procedure TSQLScript.Run(const Text:String; const Output:TSQLResultProc);
begin
  SQL:=Text;
  P:=1;
  Next;
  try
    while Token<>'' do
      if not Accept(';') then
      try
        Statement(Output);
      finally
        FJoined:=nil;
        FreeAndNil(Files);
      end;
  finally
    SQL:='';
  end;
end;

{$I BI.SQL.Script.Output.inc}

class procedure TSQLScript.Execute(const Text:String; const Output:TSQLResultProc);
var Script:TSQLScript;
begin
  Script:=TSQLScript.Create;
  try
    Script.Run(Text,Output);
  finally
    Script.Free;
  end;
end;

class procedure TSQLScript.ExecuteFile(const FileName:String; const Output:TSQLResultProc);
var Lines:TStringList;
begin
  Lines:=TStringList.Create;
  try
    Lines.LoadFromFile(FileName,TEncoding.UTF8);
    Execute(Lines.Text,Output);
  finally
    Lines.Free;
  end;
end;

end.
