{*********************************************}
{  TeeBI Software Library                     }
{  PDF data import                            }
{  Copyright (c) 2015-2026 by Steema Software }
{  All Rights Reserved                        }
{*********************************************}
unit BI.PDF;

interface

uses
  System.Classes, System.SysUtils,
  BI.Arrays, BI.DataItem, BI.DataSource;

type
  EPDFImport=class(EBIException);

  // Basic PDF text importer. It supports text content streams, but not OCR.
  TPDFSource=class(TBIFileSource)
  private
    class function ExtractText(const AStream:TStream):TStrings; static;
    class function ImportText(const AText:TStrings):TDataArray; static;
  protected
    function DoImportFile(const FileName:String):TDataArray; override;
    function DoImportStream(const AExtension:String; const AStream:TStream):TDataArray; override;
  public
    class function FileFilter:TFileFilters; override;
    class function Supports(const Extension:String):Boolean; override;
  end;

implementation

uses
  System.ZLib, System.Generics.Collections, System.Generics.Defaults,
  System.RegularExpressions, BI.CSV;

type
  TPDFTextRun=record
    X,Y : Double;
    Text : String;
  end;

  TPDFTextExtractor=class
  private
    FData : TBytes;
    FLines : TStrings;
    FTable : TStrings;
    FTableScore : Integer;
    FRuns : TList<TPDFTextRun>;
    FFonts : TDictionary<String,String>;

    procedure ReadFontMaps(const All:RawByteString);
    class function DecodeStream(Content:RawByteString; const Dictionary:RawByteString):RawByteString; static;

    procedure FindTable;

    class function DecodeASCII85(const S:RawByteString):TBytes; static;
    class function BytesToRaw(const AData:TBytes):RawByteString; static;
    class function DecodePDFString(const S:RawByteString; const FontMap:String):String; static;
    class function Inflate(const AData:TBytes):TBytes; static;
    class function IsWhite(const C:AnsiChar):Boolean; static;
    class function RawToBytes(const S:RawByteString):TBytes; static;

    procedure AddLine;
    procedure AddText(const S:String);
    procedure ExtractContent(const S:RawByteString);
    function ParseHex(const S:RawByteString; var P:Integer):RawByteString;
    function ParseLiteral(const S:RawByteString; var P:Integer):RawByteString;
    procedure ParseTextBlock(const S:RawByteString; var P:Integer);
  public
    Constructor Create(const AStream:TStream);
    function Extract:TStrings;
  end;

class function TPDFTextExtractor.BytesToRaw(const AData:TBytes):RawByteString;
begin
  SetLength(result,Length(AData));

  if Length(AData)>0 then
     Move(AData[0],result[1],Length(AData));
end;

class function TPDFTextExtractor.RawToBytes(const S:RawByteString):TBytes;
begin
  SetLength(result,Length(S));

  if Length(S)>0 then
     Move(S[1],result[0],Length(S));
end;

class function TPDFTextExtractor.DecodeASCII85(const S:RawByteString):TBytes;
var Accumulator : UInt64;
    C : AnsiChar;
    Count,
    P,
    T : Integer;
    Output : RawByteString;

  procedure Emit(const ACount:Integer);
  var B : Integer;
  begin
    for B:=3 downto 4-ACount do
        Output:=Output+AnsiChar((Accumulator shr (B*8)) and $FF);
  end;

begin
  Output:='';
  Accumulator:=0;
  Count:=0;
  P:=1;

  while P<=Length(S) do
  begin
    C:=S[P];
    Inc(P);

    if IsWhite(C) then
       Continue;

    if C='~' then
       Break;

    if (C='z') and (Count=0) then
    begin
      Output:=Output+#0#0#0#0;
      Continue;
    end;

    if not (C in ['!'..'u']) then
       Continue;

    Accumulator:=Accumulator*85+Ord(C)-Ord('!');
    Inc(Count);

    if Count=5 then
    begin
      Emit(4);
      Accumulator:=0;
      Count:=0;
    end;
  end;

  if Count>1 then
  begin
    for T:=Count to 4 do
        Accumulator:=Accumulator*85+84;

    Emit(Count-1);
  end;

  result:=RawToBytes(Output);
end;

Constructor TPDFTextExtractor.Create(const AStream:TStream);
var OldPosition : Int64;
begin
  inherited Create;

  OldPosition:=AStream.Position;
  try
    SetLength(FData,AStream.Size-AStream.Position);

    if Length(FData)>0 then
       AStream.ReadBuffer(FData[0],Length(FData));
  finally
    AStream.Position:=OldPosition;
  end;
end;

class function TPDFTextExtractor.Inflate(const AData:TBytes):TBytes;
var Input : TBytesStream;
    Output : TMemoryStream;
    Z : TDecompressionStream;
begin
  result:=nil;
  Input:=TBytesStream.Create(AData);
  try
    Output:=TMemoryStream.Create;
    try
      Z:=TDecompressionStream.Create(Input);
      try
        Output.CopyFrom(Z,0);
      finally
        Z.Free;
      end;

      SetLength(result,Output.Size);

      if Output.Size>0 then
      begin
        Output.Position:=0;
        Output.ReadBuffer(result[0],Output.Size);
      end;
    finally
      Output.Free;
    end;
  finally
    Input.Free;
  end;
end;

class function TPDFTextExtractor.IsWhite(const C:AnsiChar):Boolean;
begin
  result:=C in [#0,#9,#10,#12,#13,' '];
end;

function TPDFTextExtractor.ParseLiteral(const S:RawByteString; var P:Integer):RawByteString;
var C : AnsiChar;
    Count,
    Depth,
    Digit : Integer;
begin
  result:='';
  Depth:=1;
  Inc(P);

  while (P<=Length(S)) and (Depth>0) do
  begin
    C:=S[P];
    Inc(P);

    if C='\' then
    begin
      if P>Length(S) then
         Break;

      C:=S[P];
      Inc(P);

      case C of
        'n': result:=result+#10;
        'r': result:=result+#13;
        't': result:=result+#9;
        'b': result:=result+#8;
        'f': result:=result+#12;
        '(',')','\': result:=result+C;
        #10: ;
        #13: if (P<=Length(S)) and (S[P]=#10) then Inc(P);
        '0'..'7':
          begin
            Digit:=Ord(C)-Ord('0');
            Count:=1;

            while (Count<3) and (P<=Length(S)) and (S[P] in ['0'..'7']) do
            begin
              Digit:=(Digit shl 3)+Ord(S[P])-Ord('0');
              Inc(P);
              Inc(Count);
            end;

            result:=result+AnsiChar(Digit);
          end;
      else
        result:=result+C;
      end;
    end
    else
    if C='(' then
    begin
      Inc(Depth);
      result:=result+C;
    end
    else
    if C=')' then
    begin
      Dec(Depth);

      if Depth>0 then
         result:=result+C;
    end
    else
      result:=result+C;
  end;
end;

function TPDFTextExtractor.ParseHex(const S:RawByteString; var P:Integer):RawByteString;

  function HexValue(const C:AnsiChar):Integer;
  begin
    case C of
      '0'..'9': result:=Ord(C)-Ord('0');
      'A'..'F': result:=Ord(C)-Ord('A')+10;
      'a'..'f': result:=Ord(C)-Ord('a')+10;
    else
      result:=-1;
    end;
  end;

var HighNibble,
    Value : Integer;
begin
  result:='';
  HighNibble:=-1;
  Inc(P);

  while (P<=Length(S)) and (S[P]<>'>') do
  begin
    Value:=HexValue(S[P]);
    Inc(P);

    if Value>=0 then
      if HighNibble<0 then
        HighNibble:=Value
      else
      begin
        result:=result+AnsiChar((HighNibble shl 4) or Value);
        HighNibble:=-1;
      end;
  end;

  if HighNibble>=0 then
     result:=result+AnsiChar(HighNibble shl 4);

  if (P<=Length(S)) and (S[P]='>') then
     Inc(P);
end;

class function TPDFTextExtractor.DecodePDFString(const S:RawByteString;
  const FontMap:String):String;
var T,Code : Integer;
begin
  if (Length(S)>=2) and (S[1]=#$FE) and (S[2]=#$FF) then
  begin
    SetLength(result,(Length(S)-2) div 2);

    for T:=1 to Length(result) do
       result[T]:=WideChar((Ord(S[T*2+1]) shl 8) or Ord(S[T*2+2]));
  end
  else
  begin
    result:=String(AnsiString(S));
    if FontMap<>'' then
    begin
      SetLength(result,Length(S));
      for T:=1 to Length(S) do
      begin
        Code:=Ord(S[T]);
        if FontMap[Code+1]<>#0 then
           result[T]:=FontMap[Code+1]
        else
           result[T]:=Char(Code);
      end;
    end;
  end;
end;

class function TPDFTextExtractor.DecodeStream(Content:RawByteString;
  const Dictionary:RawByteString):RawByteString;
begin
  try
    if Pos(RawByteString('/ASCII85Decode'),Dictionary)>0 then
       Content:=BytesToRaw(DecodeASCII85(Content));

    if Pos(RawByteString('/FlateDecode'),Dictionary)>0 then
       Content:=BytesToRaw(Inflate(RawToBytes(Content)));

    result:=Content;
  except
    result:='';
  end;
end;

procedure TPDFTextExtractor.ReadFontMaps(const All:RawByteString);
const StreamToken : RawByteString='stream';
var Content : RawByteString;
    Document, Map, FontName : String;
    Obj, Name, UnicodeRef, Block, Pair : TMatch;
    Objects : TDictionary<String,TMatch>;
    StreamFirst,StreamLast,P,Code,Value : Integer;
begin
  if Pos(RawByteString('/ToUnicode'),All)=0 then
     Exit;

  // Preserve byte offsets when searching object headers in the document.
  SetLength(Document,Length(All));
  for P:=1 to Length(All) do
      Document[P]:=Char(Ord(All[P]));

  Objects:=TDictionary<String,TMatch>.Create;
  try
    for Obj in TRegEx.Matches(Document,'(?m)^([0-9]+[ \t]+[0-9]+)[ \t]+obj\b') do
        Objects.AddOrSetValue(Obj.Groups[1].Value,Obj);

    for Obj in Objects.Values do
    begin
      P:=Pos('endobj',Document,Obj.Index+Obj.Length);
      if P=0 then
         Continue;

      Map:=Copy(Document,Obj.Index+Obj.Length,P-Obj.Index-Obj.Length);
      Name:=TRegEx.Match(Map,'/Name\s+(/[^\s/<>()\[\]]+)');
      UnicodeRef:=TRegEx.Match(Map,'/ToUnicode\s+([0-9]+[ \t]+[0-9]+)\s+R');
      if not (Name.Success and UnicodeRef.Success) then
         Continue;

      FontName:=Name.Groups[1].Value;
      if not Objects.TryGetValue(UnicodeRef.Groups[1].Value,Block) then
         Continue;

      P:=Block.Index+Block.Length;
      StreamFirst:=Pos(StreamToken,All,P);
      if (StreamFirst=0) or (StreamFirst>=Pos('endobj',Document,P)) then
         Continue;

      StreamLast:=Pos(RawByteString('endstream'),All,StreamFirst+Length(StreamToken));
      if StreamLast=0 then
         Continue;

      Code:=StreamFirst+Length(StreamToken);
      if All[Code]=#13 then Inc(Code);
      if All[Code]=#10 then Inc(Code);

      Content:=DecodeStream(Copy(All,Code,StreamLast-Code),Copy(All,P,StreamFirst-P));
      Map:=StringOfChar(#0,256);
      for Block in TRegEx.Matches(String(Content),'(?s)beginbfchar(.*?)endbfchar') do
          for Pair in TRegEx.Matches(Block.Groups[1].Value,'<([0-9A-Fa-f]{2})>\s*<([0-9A-Fa-f]{4})>') do
          begin
            Code:=StrToInt('$'+Pair.Groups[1].Value);
            Value:=StrToInt('$'+Pair.Groups[2].Value);
            Map[Code+1]:=Char(Value);
          end;

      FFonts.AddOrSetValue(FontName,Map);
    end;
  finally
    Objects.Free;
  end;
end;

procedure TPDFTextExtractor.AddLine;
begin
  if (FLines.Count=0) or (FLines[FLines.Count-1]<>'') then
     FLines.Add('');
end;

procedure TPDFTextExtractor.AddText(const S:String);
var Current : String;
begin
  if S='' then
     Exit;

  if FLines.Count=0 then
     FLines.Add('');

  Current:=FLines[FLines.Count-1];

  if Current<>'' then
     Current:=Current+#9;

  FLines[FLines.Count-1]:=Current+S;
end;

procedure TPDFTextExtractor.ParseTextBlock(const S:RawByteString; var P:Integer);
var C : AnsiChar;
    Pending : RawByteString;
    Start : Integer;
    Token,FontName,FontMap : String;
    Number, X, Y : Double;
    NumberCount : Integer;
    Positioned : Boolean;
    Run : TPDFTextRun;
begin
  NumberCount:=0;
  Positioned:=False;
  X:=0;
  Y:=0;
  Pending:='';

  while P<=Length(S) do
  begin
    C:=S[P];

    if C='(' then
      Pending:=Pending+ParseLiteral(S,P)
    else
    if (C='<') and (P<Length(S)) and (S[P+1]<>'<') then
      Pending:=Pending+ParseHex(S,P)
    else
    if IsWhite(C) or (C in [')','[',']','<','>']) then
      Inc(P)
    else
    begin
      Start:=P;

      while (P<=Length(S)) and not IsWhite(S[P]) and
            not (S[P] in ['(',')','[',']','<','>']) do Inc(P);

      Token:=String(Copy(S,Start,P-Start));

      if (Token<>'') and (Token[1]='/') then
         FontName:=Token
      else
      if Token='Tf' then
         if not FFonts.TryGetValue(FontName,FontMap) then
            FontMap:='';

      if TryStrToFloat(Token,Number,TFormatSettings.Invariant) then
      begin
        X:=Y;
        Y:=Number;
        Inc(NumberCount);
        Continue;
      end;

      if Token='Tm' then
      begin
        Positioned:=NumberCount=6;
        if Positioned then
        begin
          Run.X:=X;
          Run.Y:=Y;
        end;
      end
      else
      if (Token='Td') or (Token='TD') or (Token='T*') then
         Positioned:=False;

      NumberCount:=0;

      if Token='ET' then
      begin
        AddLine;
        Exit;
      end
      else
      if (Token='Tj') or (Token='TJ') then
      begin
        Run.Text:=DecodePDFString(Pending,FontMap);
        AddText(Run.Text);
        if Positioned and (Trim(Run.Text)<>'') then
           FRuns.Add(Run);
        Positioned:=False;
        Pending:='';
      end
      else
      if (Token='''') or (Token='"') then
      begin
        AddLine;
        AddText(DecodePDFString(Pending,FontMap));
        Pending:='';
      end
      else
      if (Token='T*') or (Token='Td') or (Token='TD') or (Token='Tm') then
        AddLine;
    end;
  end;
end;

procedure TPDFTextExtractor.ExtractContent(const S:RawByteString);
var P,
    Start : Integer;
    Token : RawByteString;
begin
  P:=1;

  while P<=Length(S) do
  begin
    while (P<=Length(S)) and IsWhite(S[P]) do Inc(P);
    Start:=P;

    while (P<=Length(S)) and not IsWhite(S[P]) do Inc(P);

    Token:=Copy(S,Start,P-Start);

    if Token='BT' then
       ParseTextBlock(S,P)
    else
    if Token='' then
       Inc(P);
  end;
end;

// Keep PDF monetary amounts machine-readable without changing the CSV importer.
function TableCellText(const Text:String):String;
var Amount : TMatch;
begin
  result:=Text;
  Amount:=TRegEx.Match(Text,'^\s*[$\x{20AC}\x{00A3}\x{00A5}\x{20B9}]\s*(-?(?:[0-9]+|[0-9]{1,3}(?:,[0-9]{3})+)(?:\.[0-9]+)?)\s*$');
  if Amount.Success then
     result:=StringReplace(Amount.Groups[1].Value,',','',[rfReplaceAll]);
end;

// Text blocks can be emitted in a different order than their visual rows.
procedure TPDFTextExtractor.FindTable;
const RowTolerance=0.75;
      ColumnTolerance=20;
var Rows : TList<TArray<TPDFTextRun>>;
    Row, Previous : TArray<TPDFTextRun>;
    Run : TPDFTextRun;
    I,J,Start,Score,BestStart,BestEnd,BestScore : Integer;
    Line,Cell : String;
    Matches : Boolean;
begin
  if FRuns.Count<4 then
     Exit;

  FRuns.Sort(TComparer<TPDFTextRun>.Construct(
    function(const A,B:TPDFTextRun):Integer
    begin
      if A.Y>B.Y then Exit(-1);
      if A.Y<B.Y then Exit(1);
      result:=0;
    end));

  Rows:=TList<TArray<TPDFTextRun>>.Create;
  try
    Row:=nil;
    for Run in FRuns do
    begin
      if (Length(Row)>0) and (Abs(Row[0].Y-Run.Y)>RowTolerance) then
      begin
        Rows.Add(Row);
        Row:=nil;
      end;

      Row:=Row+[Run];
    end;
    Rows.Add(Row);

    Start:=0;
    BestStart:=0;
    BestEnd:=-1;
    BestScore:=FTableScore;
    Previous:=nil;
    for I:=0 to Rows.Count-1 do
    begin
      Row:=Rows[I];
      TArray.Sort<TPDFTextRun>(Row,TComparer<TPDFTextRun>.Construct(
        function(const A,B:TPDFTextRun):Integer
        begin
          if A.X<B.X then Exit(-1);
          if A.X>B.X then Exit(1);
          result:=0;
        end));

      Matches:=(Length(Row)>1) and (Length(Row)=Length(Previous));
      if Matches then
         for J:=0 to High(Row) do
             if (Abs(Row[J].X-Previous[J].X)>ColumnTolerance) or
                ((J>0) and (Row[J].X-Row[J-1].X<=RowTolerance)) then
             begin
               Matches:=False;
               Break;
             end;

      if not Matches then
         Start:=I;

      Score:=(I-Start+1)*Length(Row);
      if (I>Start) and (Score>BestScore) then
      begin
        BestStart:=Start;
        BestEnd:=I;
        BestScore:=Score;
      end;

      Previous:=Row;
    end;

    if BestEnd>=0 then
    begin
      FTableScore:=BestScore;
      FTable.Clear;
      for J:=BestStart to BestEnd do
      begin
        Line:='';
        for Run in Rows[J] do
        begin
          if Line<>'' then
             Line:=Line+#9;
          Cell:=TableCellText(Run.Text);
          if (Pos(#9,Cell)>0) or (Pos('"',Cell)>0) then
             Cell:='"'+StringReplace(Cell,'"','""',[rfReplaceAll])+'"';
          Line:=Line+Cell;
        end;
        FTable.Add(Line);
      end;
    end;
  finally
    Rows.Free;
  end;
end;

function TPDFTextExtractor.Extract:TStrings;
const StreamToken : RawByteString='stream';
      EndStreamToken : RawByteString='endstream';
var All,
    Content,
    Dictionary : RawByteString;
    DictStart,
    P,
    StreamEnd,
    StreamStart : Integer;
begin
  FLines:=TStringList.Create;
  FTable:=TStringList.Create;
  FRuns:=TList<TPDFTextRun>.Create;
  FFonts:=TDictionary<String,String>.Create;
  try
    All:=BytesToRaw(FData);
    ReadFontMaps(All);
    P:=1;

    while P<=Length(All) do
    begin
      StreamStart:=Pos(StreamToken,Copy(All,P,MaxInt));

      if StreamStart=0 then
         Break;

      StreamStart:=P+StreamStart-1;

      P:=StreamStart+Length(StreamToken);

      if (P<=Length(All)) and (All[P]=#13) then Inc(P);
      if (P<=Length(All)) and (All[P]=#10) then Inc(P);

      StreamEnd:=Pos(EndStreamToken,Copy(All,P,MaxInt));

      if StreamEnd=0 then
         Break;

      StreamEnd:=P+StreamEnd-1;
      Content:=Copy(All,P,StreamEnd-P);

      DictStart:=StreamStart-2048;
      if DictStart<1 then DictStart:=1;
      Dictionary:=Copy(All,DictStart,StreamStart-DictStart);

      Content:=DecodeStream(Content,Dictionary);

      if Content<>'' then
      begin
        FRuns.Clear;
        ExtractContent(Content);
        FindTable;
      end;

      P:=StreamEnd+Length(EndStreamToken);
    end;

    while (FLines.Count>0) and (Trim(FLines[FLines.Count-1])='') do
      FLines.Delete(FLines.Count-1);

    if FTable.Count>0 then
    begin
      result:=FTable;
      FTable:=nil;
    end
    else
    begin
      result:=FLines;
      FLines:=nil;
    end;
  finally
    FFonts.Free;
    FRuns.Free;
    FTable.Free;
    FLines.Free;
  end;
end;

class function TPDFSource.ExtractText(const AStream:TStream):TStrings;
var Extractor : TPDFTextExtractor;
begin
  Extractor:=TPDFTextExtractor.Create(AStream);
  try
    result:=Extractor.Extract;
  finally
    Extractor.Free;
  end;
end;

class function TPDFSource.ImportText(const AText:TStrings):TDataArray;
var CSV : TBICSV;
begin
  if AText.Count=0 then
     raise EPDFImport.Create('No importable text was found in the PDF file');

  CSV:=TBICSV.Create;
  try
    CSV.Delimiter:=#9;
    result:=CSV.Import(AText);
  finally
    CSV.Free;
  end;
end;

function TPDFSource.DoImportFile(const FileName:String):TDataArray;
var Stream : TFileStream;
begin
  Stream:=TFileStream.Create(FileName,fmOpenRead or fmShareDenyWrite);
  try
    result:=DoImportStream('.pdf',Stream);

    if Length(result)=1 then
       if result[0]<>nil then
          result[0].Name:=NameOfFile(FileName);
  finally
    Stream.Free;
  end;
end;

function TPDFSource.DoImportStream(const AExtension:String;
  const AStream:TStream):TDataArray;
var Text : TStrings;
begin
  if not Supports(AExtension) then
  begin
    result:=inherited;
    Exit;
  end;

  Text:=ExtractText(AStream);
  try
    result:=ImportText(Text);
  finally
    Text.Free;
  end;
end;

class function TPDFSource.FileFilter:TFileFilters;
begin
  result:=nil;
  result.Add('PDF files','*.pdf');
end;

class function TPDFSource.Supports(const Extension:String):Boolean;
begin
  result:=SameText(Extension,'.PDF');
end;

initialization
  TBIFileImporters.RegisterClass(TPDFSource);

finalization
  TBIFileImporters.UnRegisterClass(TPDFSource);

end.
