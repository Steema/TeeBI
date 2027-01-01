{*********************************************}
{  TeeBI Software Library                     }
{  CSV/TSV I/O and INI, YAML, TOML import    }
{  Copyright (c) 2015-2026 by Steema Software }
{  All Rights Reserved                        }
{*********************************************}
unit BI.CSV;

interface

uses
  {System.}Classes, {System.}Types,
  {$IFDEF FPC}
  BI.FPC,
  {$ELSE}
  System.Diagnostics,
  {$ENDIF}
  {System.}SysUtils, BI.DataItem, BI.DataSource, BI.Arrays, BI.Arrays.Strings,
  BI.Persist;

type
  EBICSV=class(EBIException);

  TTextHeaders=(Auto,Yes,No);

  TCSVHeader=record
  private
    DefaultCount : Integer;
    Detected : Boolean;
    HasHeader : TTextHeaders;
  public
    Count : Integer;
    Headers : TTextHeaders;
  end;

  TBICSV=class(TBITextSource)
  private
    DeltaCapacity : Integer;

    tmpCount,
    tmpCurrent : TInteger;

    PendingGuess : Boolean;
    PaddingDelimiter : Char;
    PaddingColumns : Integer;

    Data : TDataItem;
    Start : TInteger;

    FItems : TDataItems;

    t1 : TStopwatch;

    class function BISplitString(const AString:String; const ADelimiter,AQuote:Char):TStringArray;
    function Dequoted(const S:String):String;
    procedure GuessDataKinds(const AData:TDataItem; const Values:TStringArray);
    function GuessDelimiter(const AText:String):TStringArray;
    function GuessHeaders(const AString:String):Boolean;

    function FinishRowByRow(const ACount:TInteger):TDataArray;
    procedure InitRowByRow;
    procedure LoadSettings(const Definition:TDataDefinition);
    procedure RowByRow(const AString:String; var ARow:TInteger);
  protected
    function InternalImportFile(const FileName:String):TDataArray; override;
  public
  const
    AutomaticDelimiter=#0;

  var
    Delimiter : Char;
    Quote : Char;

    Header : TCSVHeader;

    Constructor Create(const Definition:TDataDefinition=nil; const MultiThread:Boolean=False); override;

    class function FileFilter:TFileFilters; override;

    class function FromFolder(const Folder:String):TDataItem; static;

    function Import(const Folder:String; Recursive:Boolean=False):TDataArray; overload;
    function Import(const Strings:TStrings):TDataArray; override;
    function ImportFile(const AFileName:String):TDataArray; override;
    function ImportText(const AText:String):TDataItem;

    class function Supports(const Extension:String):Boolean; override;
  end;

  TBIConfigSource=class(TBITextSource)
  public
    function Import(const Strings:TStrings):TDataArray; override;
  end;

  TBIINI=class(TBIConfigSource)
  public
    class function FileFilter:TFileFilters; override;
    class function Supports(const Extension:String):Boolean; override;
  end;

  TBIYAML=class(TBIConfigSource)
  public
    class function FileFilter:TFileFilters; override;
    class function Supports(const Extension:String):Boolean; override;
  end;

  TBITOML=class(TBIConfigSource)
  public
    class function FileFilter:TFileFilters; override;
    class function Supports(const Extension:String):Boolean; override;
  end;

  TBICSVExport=class(TBITextExport)
  private
    {$IFDEF FPC}
    IItems : TStrings;
    procedure FpcAddRows(const AIndex:TInteger);
    {$ENDIF}

    function Headers(const Prefix:String; const AItems:TDataArray):String;
    function Quoted(const S:String):String; inline;
    function Row(const AIndex:TInteger; const AItems:TDataArray):String;
  protected
    procedure DoEmit(const AItems: TStrings); override;
  public
    Delimiter : Char;
    Header : Boolean;
    Quote : Char;

    Constructor Create; override;

    class function Supports(const Extension:String):Boolean; override;

    class function FileFilter:TFileFilters; override;
  end;

implementation

{.$DEFINE BISTREAMREADER} // <-- Faster than TStreamReader

uses
  {$IFNDEF FPC}
  System.StrUtils,
  {$ENDIF}

  {$IFDEF BISTREAMREADER}
  BI.Streams.Reader,
  {$ENDIF}

  BI.Expression,
  BI.Languages.English;

{ TBICSV }

Constructor TBICSV.Create(const Definition:TDataDefinition; const MultiThread: Boolean);
begin
  inherited;

  Quote:='"';
  Delimiter:=TBICSV.AutomaticDelimiter;
  MissingValue:='';

  Header.Headers:=TTextHeaders.Auto;
  Header.Count:=1;

  if Definition<>nil then
     LoadSettings(Definition);
end;

procedure TBICSV.LoadSettings(const Definition:TDataDefinition);
var tmp : String;
begin
  tmp:=Definition['Quote'];

  if tmp<>'' then
     Quote:=tmp[1];

  tmp:=Definition['Delimiter'];

  if tmp<>'' then
     Delimiter:=tmp[1];

  tmp:=Definition['HeaderCount'];

  if tmp<>'' then
     Header.Count:=StrToIntDef(tmp,Header.Count);

  tmp:=Definition['Headers'];

  if SameText(tmp,'Yes') then
     Header.Headers:=TTextHeaders.Yes
  else
  if SameText(tmp,'No') then
     Header.Headers:=TTextHeaders.No;
end;

function TBICSV.Import(const Folder:String; Recursive: Boolean): TDataArray;
var tmp : String;
begin
  tmp:=Trim(IncludePattern);

  if tmp='' then
     tmp:='*.csv';

  result:=Import(Folder,tmp,ExcludePattern,Recursive);
end;

function TBICSV.Dequoted(const S:String):String;
begin
  result:={$IFDEF FPC}AnsiDequotedStr(Trim(S),Quote){$ELSE}S.Trim.DeQuotedString(Quote){$ENDIF};
end;

{$DEFINE BIBATCH}

function TBICSV.InternalImportFile(const FileName: String): TDataArray;

  // Expand Data size if necessary
  procedure EnsureCount(const ACount:TInteger);
  begin
    if Data.Count<ACount then
    begin
      Data.Resize(ACount+DeltaCapacity);
      Inc(DeltaCapacity,128);
      tmpCount:=Data.Count;
    end;
  end;

var tmpR : {$IFDEF BISTREAMREADER}TBIStreamReader{$ELSE}TStreamReader{$ENDIF};

    tmpPercent,
    OldPercent : Integer;

    tmpPos,
    tmpSize : Int64;
    tmpCancel : Boolean;

    tmpRow : TInteger;

    {$IFDEF BIBATCH}
    t : Integer;
    tmpStrings : Array[0..1023] of String;
    tmpS : String;
    tmpBatchCount : Integer;
    BatchChars : Int64;
    {$ELSE}
    tmpS : String;
    {$ENDIF}
begin
  tmpCancel:=False;
  DoProgress(0,tmpCancel);

  if not tmpCancel then
  begin
    tmpSize:=GetFileSize(FileName);
    OldPercent:=0;
    tmpPos:=0;

    tmpR:= {$IFDEF BISTREAMREADER}TBIStreamReader{$ELSE}TStreamReader{$ENDIF}.{$IFDEF FPC}CreateFile{$ELSE}Create{$ENDIF}(FileName
           {$IFDEF FPC}){$ELSE}, TEncoding.UTF8, True, 65536){$ENDIF};
    try
      InitRowByRow;

      tmpRow:=0;

      while not tmpR.EndOfStream do
      begin
        {$IFDEF BIBATCH}
        // Speed Test: Fill a batch of strings and process them all

        tmpBatchCount:=0;
        while not tmpR.EndOfStream do
        begin
          tmpS:=Trim(tmpR.ReadLine);

          if tmpS<>'' then
          begin
            tmpStrings[tmpBatchCount]:=tmpS;
            Inc(tmpBatchCount);

            if tmpBatchCount>1024-1 then
               break;
          end;
        end;

        if (tmpCount=0) and (tmpBatchCount>0) then
        begin
          // Sample the whole first batch so one short line cannot inflate capacity.
          BatchChars:=0;
          for t:=0 to tmpBatchCount-1 do
              Inc(BatchChars,Length(tmpStrings[t])+1); // Include a line break

          EnsureCount(Round(tmpSize / BatchChars * tmpBatchCount));
        end
        else
           EnsureCount(tmpRow+tmpBatchCount);

        for t:=0 to tmpBatchCount-1 do
        begin
          RowByRow(tmpStrings[t],tmpRow);
          Inc(tmpRow);
        end;

        {$ELSE}
        tmpS:=Trim(tmpR.ReadLine);

        if tmpS<>'' then
        begin
          EnsureCount(tmpRow+1);
          RowByRow(tmpS,tmpRow);
          Inc(tmpRow);
        end;
        {$ENDIF}

        if Assigned(OnProgress) then
        begin
          {$IFDEF BIBATCH}
          for t:=0 to tmpBatchCount-1 do
              Inc(tmpPos,Length(tmpStrings[t]));
          {$ELSE}
          Inc(tmpPos,Length(tmpS)); // <-- do not * SizeOf(Char)
          {$ENDIF}

          tmpPercent:=Round(100*tmpPos/tmpSize);

          if tmpPercent<>OldPercent then
          begin
            OldPercent:=tmpPercent;
            OnProgress(Self,OldPercent,tmpCancel);

            if tmpCancel then
               break;
          end;
        end;
      end;

      if tmpCancel then
      begin
        Data.Free;
        Data:=nil;
        result:=nil;
      end
      else
        result:=FinishRowByRow(tmpRow);
    finally
      Header.Count:=Header.DefaultCount;  // return to default (1)

      tmpR.Free;
    end;
  end;

  DoProgress(100,tmpCancel);
end;

// Try to recognize the Delimiter character that separates fields in AText
function TBICSV.GuessDelimiter(const AText:String):TStringArray;

  procedure TryDelimiter(const ADelimiter:Char);
  var L,
      tmp : Integer;
      tmpResult : TStringArray;
  begin
    tmp:=Length(result);

    tmpResult:=BISplitString(AText,ADelimiter,Quote);

    L:=Length(tmpResult);

    if L>tmp then
    begin
      if L>1 then
         Delimiter:=ADelimiter;

      result:=tmpResult;
    end;
  end;

begin
  result:=nil;

  if Delimiter=TBICSV.AutomaticDelimiter then
  begin
    TryDelimiter(',');
    TryDelimiter(#9);
    TryDelimiter(';');

    if Delimiter=TBICSV.AutomaticDelimiter then
       TryDelimiter(' ');
  end
  else
    TryDelimiter(Delimiter);
end;

{$IFNDEF FPC}
function IsQuoted(const S:String):Boolean;
begin
  result:=(S.StartsWith('"') and S.EndsWith('"')) or
          (S.StartsWith(''') and S.EndsWith('''));
end;
{$ENDIF}

function IsText(const S:String):Boolean;
var DummyDate : TDateTime;
begin
  result:=(not TStringToFloat.TryConvert(S)) and
          (not TDateTimeExpression.TryParse(S,DummyDate));
end;

function AreTitles(const Fields:TStringArray):Boolean;
var S : String;
begin
  for S in Fields do
      if (not IsQuoted(S)) and (not IsText(S)) then
          Exit(False);

  result:=True;
end;

type
  TDataItemsAccess=class(TDataItems);
  TDataAccess=class(TDataItem);

function TBICSV.GuessHeaders(const AString:String):Boolean;
var tmpHeader : String;
    Fields : TStringArray;

    t,
    n : Integer;

    tmpData : TDataItem;
begin
  result:=False;

  if Header.Headers=TTextHeaders.Auto then
     tmpHeader:=Trim(AString)
  else
  if (tmpCurrent=Header.Count-1) and (Header.Count>0) then
     tmpHeader:=Trim(AString)
  else
     tmpHeader:='';

  if tmpHeader<>'' then
  begin
    // Bottleneck;
    //Fields:=Header.Split([Delimiter],Quote,Quote,TStringSplitOptions.None);

    Header.HasHeader:=Header.Headers;

    Fields:=GuessDelimiter(tmpHeader);

    n:=Length(Fields);

    if Header.HasHeader<>TTextHeaders.Auto then
       if n=0 then
          if not CallOnError(BIMsg_CSV_FirstRowNoFields) then
             raise EBICSV.Create(BIMsg_CSV_FirstRowNoFields);

    if Header.HasHeader=TTextHeaders.Auto then
    begin
      if (n=0) or (not AreTitles(Fields)) then
      begin
        Header.HasHeader:=TTextHeaders.No;
        Header.Count:=0;

        for t:=0 to High(Fields) do
            Fields[t]:='Item_'+IntToStr(t);
      end
      else
      begin
        Header.HasHeader:=TTextHeaders.Yes;
        Header.Count:=tmpCurrent; //tmpHeaderIndex+1;
      end;
    end;

    for t:=0 to High(Fields) do
    begin
      tmpData:=TDataItem.Create;

      // Expensive, but necessary.
      // Fix duplicate field names (due to lower/upper case, etc)
      tmpData.Name:=FItems.UniqueName(Dequoted(Fields[t]));

      TDataItemsAccess(FItems).AddDirect(tmpData); // <-- speed opt
    end;

    if tmpCount>0 then
       if Header.HasHeader=TTextHeaders.Yes then
          TDataAccess(Data).FCount:=tmpCount-Header.Count
       else
          TDataAccess(Data).FCount:=tmpCount-1;

    result:=True;
  end;
end;

procedure TBICSV.GuessDataKinds(const AData:TDataItem; const Values:TStringArray);
var t : Integer;
begin
  for t:=0 to High(Values) do
      TDataAccess(AData.Items[t]).FKind:=GuessKind(Values[t]);
end;

class function TBICSV.BISplitString(const AString:String; const ADelimiter,AQuote:Char):TStringArray;
begin
  result:=TStringArray.Split(AString,ADelimiter,AQuote);
end;

procedure TBICSV.RowByRow(const AString:String; var ARow:TInteger);

  procedure DoGuessKinds;
  var Values : TStringArray;
      t : Integer;
  begin
    // Bottleneck:
    Values:=BISplitString(AString,Delimiter,Quote);

    // Add potential missing header columns
    for t:=FItems.Count to High(Values) do
        FItems.Add('Unknown '+IntToStr(t),dkUnknown);

    GuessDataKinds(Data,Values);

    if tmpCount>Start then
       Data.Resize(tmpCount-Start);
  end;

  procedure DoImportLine;
  var
    Pos : Integer;
    Value : String;

    // Nine decimal digits always fit in Int32. Leave longer numbers,
    // type changes and configured missing values to SetColumn.
    function StoreInteger(const Col:TDataItem; const First,Size:Integer):Boolean;
    var I,Last,N,Digit:Integer;
        Negative:Boolean;
    begin
      result:=False;
      if (Size=0) or (Size>10) or (ARow>=Col.Count) then Exit;
      if (not IgnoreMissing) and (Length(MissingValue)=Size) then Exit;

      I:=First;
      Last:=First+Size;
      Negative:=AString[I]='-';
      if Negative then Inc(I);
      if (I=Last) or (Last-I>9) then Exit;

      N:=0;
      repeat
        Digit:=Ord(AString[I])-Ord('0');
        if (Digit<0) or (Digit>9) then Exit;
        N:=N*10+Digit;
        Inc(I);
      until I=Last;

      if Negative then N:=-N;
      Col.Int32Data[ARow]:=N;
      result:=True;
    end;

    procedure AddItem(const First,Size:Integer);

      procedure AddNewData; // <-- local proc to avoid always call to StrArrayClr
      begin
        FItems.Add('Unknown '+IntToStr(Pos),dkUnknown);
      end;

    var tmp : TDataItem;
    begin
      Inc(Pos);

      if FItems.Count<=Pos then
         AddNewData;

      tmp:=FItems[Pos];

      if (tmp.Kind=dkInt32) and StoreInteger(tmp,First,Size) then Exit;

      Value:=Copy(AString,First,Size);

      // For special cases, try to set data Kind now:
      if tmp.Kind=TDataKind.dkUnknown then
      begin
        TDataAccess(tmp).FKind:=GuessKind(Value);
        tmp.Resize(Data.Count);
      end;

      SetColumn(tmp,ARow,Value);
    end;

    // Experiment using PChar (not portable). No big gain.
    {.$DEFINE PARSEPCHAR}

    {$IFDEF PARSEPCHAR}
    procedure DoParseLinePChar;
    var InQuote : Boolean;
        c  : PChar;
        ValueStart : PChar;
    begin
      InQuote:=False;

      c:=PChar(AString);
      ValueStart:=c;

      while c^>#0 do
      begin
        if c^=Quote then
        begin
          if InQuote then
             InQuote:=False
          else
          begin
            InQuote:=True;
            ValueStart:=c+1;
          end;
        end
        else
        if (not InQuote) and (c^=Delimiter) then
        begin
          AddItem(ValueStart-PChar(AString)+1,c-ValueStart);
          ValueStart:=c+1;
        end;

        Inc(c);
      end;

      if c>ValueStart then
      begin
        AddItem(ValueStart-PChar(AString)+1,c-ValueStart);
      end;
    end;

    {$ELSE}
    procedure DoParseLine;
    var L,
        i : Integer;
        InQuote : Boolean;
        c : Char;

        ValueStart,
        ValueSize : Integer;
    begin
      i:=1;
      InQuote:=False;

      ValueSize:=0;
      ValueStart:=i;

      L:=Length(AString);

      while i<=L do
      begin
        c:=AString[i];

        if c=Quote then
        begin
          if InQuote then
             InQuote:=False
          else
          begin
            InQuote:=True;

            ValueSize:=0;
            ValueStart:=i+1;
          end;
        end
        else
        if (not InQuote) and (c=Delimiter) then
        begin
          AddItem(ValueStart,ValueSize);

          if Delimiter=' ' then
             while i+1<=L do
               if AString[i+1]=Delimiter then
                  Inc(i)
               else
                  break;

          ValueSize:=0;
          ValueStart:=i+1;
        end
        else
          Inc(ValueSize);

        Inc(i);
      end;

      if ValueSize>0 then
      begin
        AddItem(ValueStart,ValueSize);
      end;
    end;
    {$ENDIF}

  begin
    if PendingGuess then
    begin
      if Delimiter=TBICSV.AutomaticDelimiter then
         GuessDelimiter(AString);

      DoGuessKinds;
      PendingGuess:=False;
    end;

    // Split String again here inline (without calling BISplitString) for
    // VITAL performance:
    // Assert(AString<>'')

    if Length(AString)>0 then
    begin
      Pos:=-1;

      {$IFDEF PARSEPCHAR}
      DoParseLinePChar;
      {$ELSE}
      DoParseLine;
      {$ENDIF}
    end;
  end;

var Leading:Integer;
begin
  // Spreadsheet exports can start with empty rows and columns. Only infer
  // padding in automatic mode, before the first populated record.
  if not Header.Detected and (Header.Headers=TTextHeaders.Auto) and
     (Header.DefaultCount=1) and (Delimiter=AutomaticDelimiter) and
     (AString<>'') and CharInSet(AString[1],[',',';']) then
  begin
    Leading:=1;
    while (Leading<Length(AString)) and (AString[Leading+1]=AString[1]) do
      Inc(Leading);
    if Leading=Length(AString) then
    begin
      ARow:=-1;
      PaddingDelimiter:=AString[1];
      PaddingColumns:=Length(AString);
      Exit;
    end;
  end;

  // Keep an untitled column if any subsequent row contains a value in it.
  if PaddingColumns>0 then
  begin
    Leading:=0;
    while (Leading<PaddingColumns) and (Leading<Length(AString)) and
          (AString[Leading+1]=PaddingDelimiter) do
      Inc(Leading);
    PaddingColumns:=Leading;
  end;

  if Header.Detected then
     DoImportLine
  else
  begin
    if Header.Count=0 then
    begin
      Header.HasHeader:=TTextHeaders.No;
      Header.Detected:=True;
    end
    else
    begin
      if (PaddingDelimiter<>#0) or (Header.Count=tmpCurrent+1) then
         Header.Detected:=GuessHeaders(AString);
    end;

    if Header.Detected then
    begin
      Start:=tmpCurrent;
      PendingGuess:=True;

      if Header.HasHeader=TTextHeaders.No then
      try
        ARow:=0;
        DoImportLine;

      except
        on Exception do
        begin
          Data.Free;
          raise;
        end;

      end
      else
        ARow:=-1;
    end;
  end;
end;

procedure TBICSV.InitRowByRow;
begin
  Data:=TDataItem.Create(True);

  // Important speed opt, cache FItems
  FItems:=Data.Items;

  t1:=TStopwatch.StartNew;

  DecimalDetected:=False;
  Header.Detected:=False;
  PaddingDelimiter:=#0;
  PaddingColumns:=0;

  Header.DefaultCount:=Header.Count;

  PendingGuess:=True;
  tmpCurrent:=0;
  DeltaCapacity:=128;
end;

function TBICSV.FinishRowByRow(const ACount:TInteger):TDataArray;
var Col:TDataItem;
begin
  Data.Resize(ACount);
  if PaddingDelimiter=Delimiter then
    while (PaddingColumns>0) and (FItems.Count>1) do
    begin
      Col:=FItems[0];
      FItems.Delete(Col);
      Col.Free;
      Dec(PaddingColumns);
    end;
  Data.History.Times.LoadingData:=t1.ElapsedMilliseconds;

  SetLength(result,1);
  result[0]:=Data;
end;

class function TBICSV.FromFolder(const Folder: String): TDataItem;
var csv : TBICSV;
begin
  csv:=TBICSV.Create;
  try
    result:=csv.Import(Folder).ToItem;
  finally
    csv.Free;
  end;
end;

function TBICSV.Import(const Strings:TStrings):TDataArray;
var tmpCancel : Boolean;
    tmpS : String;
    tmpRow : TInteger;
begin
  tmpCancel:=False;
  DoProgress(0,tmpCancel);

  if Assigned(Strings) and (Strings.Count>0) then
  begin
    InitRowByRow;

    tmpCount:=Strings.Count;

    tmpRow:=0;

    Data.Resize(tmpCount);

    while tmpCurrent<tmpCount do
    begin
      tmpS:=Trim(Strings[tmpCurrent]);

      if tmpS<>'' then
      begin
        RowByRow(tmpS,tmpRow);
        Inc(tmpRow);
      end;

      if Assigned(OnProgress) then
         DoProgress(100*tmpCurrent/tmpCount,tmpCancel);

      if tmpCancel then
      begin
        Data.Free;
        result:=nil;
        Exit;
      end;

      Inc(tmpCurrent);
    end;

    result:=FinishRowByRow(tmpRow);
  end
  else
    result:=nil;

  DoProgress(100,tmpCancel);
end;

function TBICSV.ImportFile(const AFileName: String): TDataArray;
begin
  result:=DoImportFile(AFileName);
end;

function TBICSV.ImportText(const AText: String): TDataItem;
var tmp : TStrings;
begin
  tmp:=TStringList.Create;
  try
    tmp.Text:=AText;
    result:=TBISource.FromData(Import(tmp));
  finally
    tmp.Free;
  end;
end;

class function TBICSV.FileFilter: TFileFilters;
begin
  result:=nil;
  result.Add('CSV files','*.csv');
  result.Add('TSV files','*.tsv');
  result.Add('Text files','*.txt');
end;

class function TBICSV.Supports(const Extension: String): Boolean;
begin
  result:=SameText(Extension,'.CSV') or
          SameText(Extension,'.TXT') or
          SameText(Extension,'.TSV');
end;

class function TBIINI.FileFilter:TFileFilters;
begin
  result:=nil;
  result.Add('INI files','*.ini');
end;

class function TBIINI.Supports(const Extension:String):Boolean;
begin
  result:=SameText(Extension,'.INI');
end;

class function TBIYAML.FileFilter:TFileFilters;
begin
  result:=nil;
  result.Add('YAML files','*.yaml;*.yml');
end;

class function TBIYAML.Supports(const Extension:String):Boolean;
begin
  result:=SameText(Extension,'.YAML') or SameText(Extension,'.YML');
end;

class function TBITOML.FileFilter:TFileFilters;
begin
  result:=nil;
  result.Add('TOML files','*.toml');
end;

class function TBITOML.Supports(const Extension:String):Boolean;
begin
  result:=SameText(Extension,'.TOML');
end;

// One table per document. Keep scalar text until all column types are known.
function TBIConfigSource.Import(const Strings:TStrings):TDataArray;
type
  TCell=record
    Row,Column:Integer;
    Value:String;
  end;
var
  Names,Sections:TStringList;
  Cells:array of TCell;
  Kinds:array of TDataKind;
  LastRow:array of Integer;
  Count,Row,Line:Integer;
  HasFields:Boolean;
  YAML,INI:Boolean;
  Settings:TFormatSettings;

  procedure Invalid;
  begin
    raise EBICSV.CreateFmt('Invalid or unsupported configuration at line %d',[Line+1]);
  end;

  function Scalar(const S:String; out Quoted:Boolean):String;
  var I:Integer;
      Q:Char;
  begin
    Quoted:=(S<>'') and ((S[1]='"') or (S[1]=''''));
    if not Quoted then
       Exit(S);

    Q:=S[1];
    if (Length(S)<2) or (S[Length(S)]<>Q) then Invalid;
    result:='';
    I:=2;
    while I<Length(S) do
    begin
      if S[I]=Q then
      begin
        Inc(I);
        if not YAML or (Q<>'''') or (I>=Length(S)) or (S[I]<>Q) then Invalid;
      end
      else if (S[I]='\') and (Q='"') and not INI then
      begin
        Inc(I);
        if I>=Length(S) then Invalid;
        case S[I] of
          'n':result:=result+#10;
          'r':result:=result+#13;
          't':result:=result+#9;
          '\','"':result:=result+S[I];
        else Invalid;
        end;
        Inc(I);
        Continue;
      end;
      result:=result+S[I];
      Inc(I);
    end;
  end;

  procedure AddCell(const Key,Raw:String; const ForceText:Boolean=False);
  var C:Integer;
      N:Int64;
      F:Double;
      K:TDataKind;
      V:String;
      Quoted:Boolean;
  begin
    if Key='' then Invalid;
    HasFields:=True;
    C:=Names.IndexOf(Key);
    if C<0 then
    begin
      if Names.Count>=Length(Kinds) then Invalid;
      C:=Names.Add(Key);
      LastRow[C]:=-1;
      Kinds[C]:=dkUnknown;
    end;
    if LastRow[C]=Row then Invalid;
    LastRow[C]:=Row;
    if ForceText then
    begin
      V:=Raw;
      Quoted:=True;
    end
    else V:=Scalar(Raw,Quoted);
    K:=dkText;
    if not Quoted then
    begin
      if YAML and ((V='') or SameText(V,'null') or (V='~')) then Exit;
      if (V='') and not INI then Invalid;
      if not INI and (V<>'') and CharInSet(V[1],['[','{','&','*','!','|','>','%']) then Invalid;
      if SameText(V,'true') or SameText(V,'false') then K:=dkBoolean
      else if TryStrToInt64(V,N) then K:=dkInt64
      else if TryStrToFloat(V,F,Settings) and (V<>'') and
              CharInSet(V[1],['0'..'9','+','-','.']) then K:=dkDouble;
    end;
    if Kinds[C]=dkUnknown then Kinds[C]:=K
    else if Kinds[C]<>K then
      if (Kinds[C] in [dkInt64,dkDouble]) and (K in [dkInt64,dkDouble]) then
         Kinds[C]:=dkDouble
      else Kinds[C]:=dkText;

    if Int64(Row+1)*Names.Count>10000000 then Invalid;
    if Count=Length(Cells) then SetLength(Cells,Count*2+32);
    Cells[Count].Row:=Row;
    Cells[Count].Column:=C;
    Cells[Count].Value:=V;
    Inc(Count);
  end;

  procedure NewRow;
  begin
    if (Row>=0) and not HasFields then Invalid;
    HasFields:=False;
    Inc(Row);
  end;

  function StripComment(const S:String):String;
  var I:Integer;
      Q:Char;
  begin
    Q:=#0;
    I:=1;
    while I<=Length(S) do
    begin
      if Q<>#0 then
      begin
        if S[I]=Q then Q:=#0
        else if (Q='"') and (S[I]='\') and not INI then Inc(I);
      end
      else if ((S[I]='#') or (INI and (S[I]=';'))) and
              ((I=1) or not (INI or YAML) or (S[I-1]<=' ')) then
         Exit(TrimRight(Copy(S,1,I-1)))
      else if (S[I]='"') or (S[I]='''') then Q:=S[I];
      Inc(I);
    end;
    result:=TrimRight(S);
  end;

  // A bare YAML key is null unless followed by a child block.
  function HasChildren(const Indent:Integer):Boolean;
  var I:Integer;
      S:String;
  begin
    for I:=Line+1 to Strings.Count-1 do
    begin
      S:=StripComment(Strings[I]);
      if S<>'' then
         Exit((Length(S)-Length(TrimLeft(S))>Indent) or
              ((Row<0) and (Copy(TrimLeft(S),1,2)='- ')));
    end;
    result:=False;
  end;

  procedure Parse;
  var S,Key,V,Group,Prefix:String;
      I,P,Indent,Depth,ListIndent,Base:Integer;
      Sequence,Quoted:Boolean;
      Levels:array[0..63] of Integer;
      Paths:array[0..63] of String;
  begin
    Depth:=0;
    ListIndent:=-1;
    Base:=-1;
    Group:='';
    for I:=0 to Strings.Count-1 do
    begin
      Line:=I;
      S:=StripComment(Strings[I]);
      if S='' then Continue;
      Indent:=Length(S)-Length(TrimLeft(S));
      S:=TrimLeft(S);
      Prefix:='';
      if YAML then
      begin
        if (S='---') and (Row<0) then Continue;
        Sequence:=(S='-') or (Copy(S,1,2)='- ');
        if Sequence then
        begin
          if ListIndent<0 then
          begin
            if (Row>=0) or (Depth>1) then Invalid;
            ListIndent:=Indent;
          end;
          if Indent<>ListIndent then Invalid;
          NewRow;
          Depth:=0;
          Delete(S,1,1);
          Base:=-1;
          if S='' then Continue;
          Inc(Indent,1+Length(S)-Length(TrimLeft(S)));
          S:=TrimLeft(S);
        end
        else if Indent<=ListIndent then Invalid;
        if Base<0 then Base:=Indent;
        while (Depth>0) and (Indent<=Levels[Depth-1]) do Dec(Depth);
        if Depth>0 then Prefix:=Paths[Depth-1]
        else if Indent<>Base then Invalid;
        P:=Pos(':',S);
        if P=0 then Invalid;
        if (P<Length(S)) and (S[P+1]>' ') then Invalid;
        Key:=Scalar(Trim(Copy(S,1,P-1)),Quoted);
        if (Key='') or (Key='<<') or (Copy(Key,1,2)='- ') then Invalid;
        Key:=Prefix+Key;
        if (P=Length(S)) and HasChildren(Indent) then
        begin
          if Depth>=Length(Paths) then Invalid;
          Levels[Depth]:=Indent;
          Paths[Depth]:=Key+'.';
          Inc(Depth);
          Continue;
        end;
      end
      else
      begin
        if S[1]='[' then
        begin
          Sequence:=Copy(S,1,2)='[[';
          if S[Length(S)]<>']' then Invalid;
          if Sequence then
          begin
            if INI or (S[Length(S)-1]<>']') then Invalid;
            Key:=Trim(Copy(S,3,Length(S)-4));
            if (Row>=0) and (Group<>Key) then Invalid;
            Group:=Key;
          end
          else
          begin
            if Group<>'' then Invalid;
            Key:=Trim(Copy(S,2,Length(S)-2));
            if Sections.IndexOf(Key)>=0 then Invalid;
            Sections.Add(Key);
          end;
          if Key='' then Invalid;
          NewRow;
          if not Sequence then AddCell('Section',Key,True);
          Continue;
        end;
        P:=Pos('=',S);
        if P=0 then Invalid;
        Key:=Scalar(Trim(Copy(S,1,P-1)),Quoted);
      end;
      if Row<0 then NewRow;
      V:=Trim(Copy(S,P+1,MaxInt));
      AddCell(Key,V);
    end;
    if (Row<0) or not HasFields then Invalid;
  end;

  function BuildTable:TDataItem;
  var I,J:Integer;
      Col:TDataItem;
  begin
    if Int64(Row+1)*Names.Count>10000000 then Invalid;
    result:=TDataItem.Create(True);
    try
      for I:=0 to Names.Count-1 do
      begin
        if Kinds[I]=dkUnknown then Kinds[I]:=dkText;
        result.Items.Add(Names[I],Kinds[I]);
      end;
      result.Resize(Row+1);
      for I:=0 to Names.Count-1 do
      begin
        Col:=result.Items[I];
        for J:=0 to Row do Col.Missing[J]:=True;
      end;
      for I:=0 to Count-1 do
        with Cells[I] do
        begin
          Col:=result.Items[Column];
          Col.Missing[Row]:=False;
          case Col.Kind of
            dkInt64:Col.Int64Data[Row]:=StrToInt64(Value);
            dkDouble:Col.DoubleData[Row]:=StrToFloat(Value,Settings);
            dkBoolean:Col.BooleanData[Row]:=SameText(Value,'true');
            dkText:Col.TextData[Row]:=Value;
          end;
        end;
    except
      result.Free;
      raise;
    end;
  end;

begin
  YAML:=Self is TBIYAML;
  INI:=Self is TBIINI;
  Settings:={$IFDEF FPC}DefaultFormatSettings{$ELSE}TFormatSettings.Create{$ENDIF};
  Settings.DecimalSeparator:='.';
  Settings.ThousandSeparator:=#0;
  HasFields:=False;
  Row:=-1;
  Line:=0;
  Count:=0;
  SetLength(Kinds,1024);
  SetLength(LastRow,1024);
  Names:=TStringList.Create;
  Sections:=TStringList.Create;
  try
    Sections.Sorted:=True;
    Parse;
    SetLength(result,1);
    result[0]:=BuildTable;
  finally
    Sections.Free;
    Names.Free;
  end;
end;

{ TBICSVExport }

Constructor TBICSVExport.Create;
begin
  inherited;

  Header:=True;
  Quote:='"';
  Delimiter:=',';
end;

function TBICSVExport.Quoted(const S:String):String;
begin
  if Quote=#0 then
     result:=S
  else
     result:=Quote+StringReplace(S,Quote,Quote+Quote,[rfReplaceAll])+Quote;
end;

function TBICSVExport.Row(const AIndex:TInteger; const AItems:TDataArray):String;
var H, t : Integer;
    tmp : String;
    Col : TDataItem;
begin
  result:='';

  H:=High(AItems);

  for t:=0 to H do
  begin
    Col:=AItems[t];

    if Col.AsTable then
    begin
      if Col.Master=nil then
         tmp:=Row(AIndex,Col.Items.AsArray)
      else
         tmp:='';
    end
    else
    if Col.Kind=TDataKind.dkUnknown then
       if Col.Items.Count>AIndex then
          tmp:=Quoted(Col.Items[AIndex].Name)
       else
          tmp:=''
    else
    begin
      tmp:=DataToString(Col,AIndex);

      if Col.Kind=dkText then
         tmp:=Quoted(tmp);
    end;

    result:=result+tmp;

    if t<H then
       result:=result+Delimiter;
  end;
end;

class function TBICSVExport.Supports(const Extension: String): Boolean;
begin
  result:=TBICSV.Supports(Extension);
end;

function TBICSVExport.Headers(const Prefix:String; const AItems:TDataArray):String;

  function Prefixed(const S:String):String;
  begin
    if Prefix='' then
       result:=S
    else
       result:=Prefix+'.'+S;
  end;

var H, t : Integer;
  tmp : String;
  Col : TDataItem;
begin
  result:='';

  H:=High(AItems);

  for t:=0 to H do
  begin
    Col:=AItems[t];

    if Col.AsTable and (Col.Master=nil) then
       tmp:=Headers(Prefixed(Col.Name),Col.Items.AsArray)
    else
       tmp:=Quoted(Prefixed(Col.Name));

    result:=result+tmp;

    if t<H then
       result:=result+Delimiter;
  end;
end;

{$IFDEF FPC}
procedure TBICSVExport.FpcAddRows(const AIndex:TInteger);
begin
  IItems.Add(Row(AIndex,Items));
end;
{$ENDIF}

procedure TBICSVExport.DoEmit(const AItems: TStrings);
var OldDecimal : Char;
begin
  OldDecimal:=FormatSettings.DecimalSeparator;
  try
    if FormatSettings.DecimalSeparator=Delimiter then
       FormatSettings.DecimalSeparator:='.';

    if Header then
       AItems.Add(Headers('',Items));

    if not SchemaOnly then
    begin
      {$IFDEF FPC}
      IItems:=AItems;
      {$ENDIF}

      Cursor.Loop(
         {$IFDEF FPC}
         FpcAddRows
         {$ELSE}
         procedure(const AIndex:TInteger)
         begin
           AItems.Add(Row(AIndex,Items));
         end
         {$ENDIF}
         );
    end;

  finally
    FormatSettings.DecimalSeparator:=OldDecimal;
  end;
end;

class function TBICSVExport.FileFilter: TFileFilters;
begin
  result:=nil;
  result.Add('CSV (Comma separated values)','*.csv');
  result.Add('TSV (Tab separated values)','*.tsv');
end;

initialization
  TBIFileImporters.RegisterClass(TBICSV);
  TBIFileImporters.RegisterClass(TBIINI);
  TBIFileImporters.RegisterClass(TBIYAML);
  TBIFileImporters.RegisterClass(TBITOML);
  TBIExporters.RegisterClass(TBICSVExport);
finalization
  TBIExporters.UnRegisterClass(TBICSVExport);
  TBIFileImporters.UnRegisterClass(TBICSV);
  TBIFileImporters.UnRegisterClass(TBIINI);
  TBIFileImporters.UnRegisterClass(TBIYAML);
  TBIFileImporters.UnRegisterClass(TBITOML);
end.
