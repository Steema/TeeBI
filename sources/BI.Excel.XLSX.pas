{*********************************************}
{  TeeBI Software Library                     }
{  Microsoft Excel XLSX import and export.    }
{                                             }
{  LibreOffice, OpenOffice                    }
{  Google Spreadsheets                        }
{                                             }
{  Copyright (c) 2015-2026 by Steema Software }
{  All Rights Reserved                        }
{*********************************************}
unit BI.Excel.XLSX;

interface

uses
  System.Classes, System.SysUtils,
  BI.DataSource, BI.DataItem, BI.Arrays, BI.Persist, BI.XMLData,
  BI.Web, BI.Excel;

type
  EExcelException=class(EBIException);

  TBIExcelXLSX=class(TBIFileSource)
  protected
    function DoImportFile(const FileName:string):TDataArray; override;
    function DoImportStream(const AExtension:string; const AStream:TStream):TDataArray; override;
  public
    class function ImportSheetText(const Text,Name:string):TDataItem; static;
    class function FileFilter: TFileFilters; override;
    class function Supports(const Extension:String):Boolean; override;
  end;

  TBIXLSXEngine=class(TBIExcelEngine)
  public
    class procedure SaveToFile(const AData:TDataItem; const AFileName:String); override;
    class procedure SaveToStream(const AData: TDataItem; const AStream: TStream);
  end;

implementation

uses
  BI.Expression, System.Zip, System.Generics.Collections,
  System.RegularExpressions, System.Math, System.DateUtils;

function ColNameToIndex(const ACellRef: string): Integer;
var
  I: Integer;
  Ch: Char;
begin
  Result := 0;
  for I := 1 to Length(ACellRef) do
  begin
    Ch := UpCase(ACellRef[I]);
    if CharInSet(Ch, ['A'..'Z']) then
    begin
      Result := Result * 26 + (Ord(Ch) - Ord('A') + 1);
      if Result>16384 then Exit(-1);
    end
    else
      Break;
  end;
  Dec(Result); // 0-based (A=0, B=1, ...)
end;

function ReadZipEntryText(AZip: TZipFile; const APath: String): String;
var
  Bytes: TBytes;
  Index: Integer;
  CleanPath: String;
begin
  Result := '';
  CleanPath := APath;
  if CleanPath.StartsWith('/') then
    Delete(CleanPath, 1, 1);

  Index := AZip.IndexOf(CleanPath);
  if Index >= 0 then
  begin
    AZip.Read(Index, Bytes);
    Result := TEncoding.UTF8.GetString(Bytes);
    if (Result<>'') and (Result[1]=#$FEFF) then Delete(Result,1,1);
  end;
end;

class function TBIExcelXLSX.FileFilter: TFileFilters;
begin
  result:=nil;
  result.Add('Spreadsheet files','*.xlsx');
end;

class function TBIExcelXLSX.Supports(const Extension:String):Boolean;
begin
  result:=SameText(Extension,'.XLSX');
end;

function EscapeXml(const S: String): String;
begin
  Result := S.Replace('&', '&amp;')
             .Replace('<', '&lt;')
             .Replace('>', '&gt;')
             .Replace('"', '&quot;')
             .Replace('''', '&apos;');
end;

function ColIndexToName(AColIndex: Integer): String; // 1-based: 1 -> A, 2 -> B
var
  Dividend, Modulo: Integer;
begin
  Result := '';
  Dividend := AColIndex;
  while Dividend > 0 do
  begin
    Modulo := (Dividend - 1) mod 26;
    Result := Chr(65 + Modulo) + Result;
    Dividend := (Dividend - Modulo) div 26;
  end;
end;

type
  TSheetCellKind=(scText,scNumber,scBoolean,scDate);
  TSheetCell=record
    Row,Col:Integer;
    Text:string;
    Kind:TSheetCellKind;
    Number:Double;
  end;
  TSheetBlocks=TArray<TArray<TSheetCell>>;

  TXlsxReader=class
  private
    Zip:TZipFile;
    Strings:TList<string>;
    Dates:TList<Boolean>;
    Date1904:Boolean;
    Remaining:Int64;
    function Parse(const Path:string):TXmlEngine;
    procedure ReadStrings;
    procedure ReadStyles;
    function ReadSheet(const Path:string):TSheetBlocks;
    function ReadCell(XML:TXmlEngine; var Cell:TSheetCell):Boolean;
  public
    constructor Create(Stream:TStream);
    destructor Destroy; override;
    procedure Read(const OnSheet:TProc<string,TSheetBlocks>);
  end;

constructor TXlsxReader.Create(Stream:TStream);
begin
  inherited Create;
  Remaining:=128*1024*1024;
  Strings:=TList<string>.Create;
  Dates:=TList<Boolean>.Create;
  Zip:=TZipFile.Create;
  Zip.Open(Stream,zmRead);
end;

destructor TXlsxReader.Destroy;
begin
  Zip.Free;
  Dates.Free;
  Strings.Free;
  inherited;
end;

function TXlsxReader.Parse(const Path:string):TXmlEngine;
var I:Integer;
    S:string;
begin
  I:=Zip.IndexOf(Path);
  if I<0 then raise EExcelException.Create('Missing XLSX part: '+Path);
  if (Zip.FileInfo[I].UncompressedSize>64*1024*1024) or
     (Zip.FileInfo[I].UncompressedSize>Remaining) then
    raise EExcelException.Create('XLSX part too large');
  Dec(Remaining,Zip.FileInfo[I].UncompressedSize);
  S:=ReadZipEntryText(Zip,Path);
  if S.Contains('<!DOCTYPE') or S.Contains(#0) then
    raise EExcelException.Create('Invalid XLSX XML');
  result:=TBIXML.CreateParser;
  try
    result.FromString(S);
    if not result.IsValid then raise EExcelException.Create('Invalid XLSX part: '+Path);
  except
    result.Free;
    raise;
  end;
end;

function RichText(XML:TXmlEngine; const Runs:Boolean=True):string;
var I:Integer;
begin
  result:='';
  for I:=0 to XML.Count-1 do
  begin
    XML.Item(I);
    if XML.LocalName='t' then result:=result+XML.Text
    else if Runs and (XML.LocalName='r') then result:=result+RichText(XML,False);
    XML.Parent;
  end;
end;

procedure TXlsxReader.ReadStrings;
var XML:TXmlEngine;
    I:Integer;
begin
  if Zip.IndexOf('xl/sharedStrings.xml')<0 then Exit;
  XML:=Parse('xl/sharedStrings.xml');
  try
    for I:=0 to XML.Count-1 do
    begin
      XML.Item(I);
      if XML.LocalName='si' then Strings.Add(RichText(XML));
      XML.Parent;
    end;
  finally
    XML.Free;
  end;
end;

procedure TXlsxReader.ReadStyles;
var XML:TXmlEngine;
    Formats:TList<Integer>;
    I,J,ID:Integer;
    Tag,Code:string;
begin
  if Zip.IndexOf('xl/styles.xml')<0 then Exit;
  XML:=Parse('xl/styles.xml');
  Formats:=TList<Integer>.Create;
  try
    for I:=0 to XML.Count-1 do
    begin
      XML.Item(I);
      Tag:=XML.LocalName;
      if (Tag='numFmts') or (Tag='cellXfs') then
        for J:=0 to XML.Count-1 do
        begin
          XML.Item(J);
          ID:=StrToIntDef(XML.GetAttribute('numFmtId'),0);
          if XML.LocalName='numFmt' then
          begin
            Code:=TRegEx.Replace(XML.GetAttribute('formatCode'),'"[^"]*"|\[[^\]]*\]|\\.','');
            if TRegEx.IsMatch(Code,'[ydhs]',[roIgnoreCase]) then Formats.Add(ID);
          end
          else if XML.LocalName='xf' then
            Dates.Add(((ID>=14) and (ID<=22)) or ((ID>=45) and (ID<=47)) or Formats.Contains(ID));
          XML.Parent;
        end;
      XML.Parent;
    end;
  finally
    Formats.Free;
    XML.Free;
  end;
end;

function TXlsxReader.ReadCell(XML:TXmlEngine; var Cell:TSheetCell):Boolean;
var I,Index:Integer;
    Stamp:TDateTime;
    T:string;
begin
  T:=XML.GetAttribute('t');
  Cell.Kind:=scText;
  Cell.Text:='';
  Cell.Number:=0;
  for I:=0 to XML.Count-1 do
  begin
    XML.Item(I);
    if XML.LocalName='v' then Cell.Text:=XML.Text
    else if XML.LocalName='is' then Cell.Text:=RichText(XML);
    XML.Parent;
  end;
  if Cell.Text='' then Exit(False);
  if T='s' then
    Cell.Text:=Strings[StrToInt(Cell.Text)]
  else if T='b' then
  begin
    Cell.Kind:=scBoolean;
    Cell.Number:=Ord((Cell.Text='1') or SameText(Cell.Text,'true'));
  end
  else if T='d' then
  begin
    if TryISO8601ToDate(Cell.Text,Stamp,False) then
    begin
      Cell.Number:=Stamp;
      Cell.Kind:=scDate;
    end;
  end
  else if ((T='') or (T='n')) and TryStrToFloat(Cell.Text,Cell.Number,TFormatSettings.Invariant) then
  begin
    Index:=StrToIntDef(XML.GetAttribute('s'),0);
    if (Index>=0) and (Index<Dates.Count) and Dates[Index] then
    begin
      Cell.Kind:=scDate;
      if Date1904 then Cell.Number:=Cell.Number+1462
      else if (Cell.Number>=1) and (Cell.Number<60) then Cell.Number:=Cell.Number+1;
    end
    else Cell.Kind:=scNumber;
  end;
  result:=Cell.Text<>'';
end;

// Separate horizontal bands first, then split each band at empty columns.
// Only populated cells are stored, even for heavily formatted worksheets.
function SplitBlocks(const Cells:TList<TSheetCell>):TSheetBlocks;
var Blocks:TList<TArray<TSheetCell>>;
    Band:TObjectList<TList<TSheetCell>>;
    Used:TArray<Integer>;
    A,B,I,J,Last:Integer;
    Part:TList<TSheetCell>;
begin
  Blocks:=TList<TArray<TSheetCell>>.Create;
  Band:=TObjectList<TList<TSheetCell>>.Create;
  try
    A:=0;
    while A<Cells.Count do
    begin
      B:=A+1;
      Last:=Cells[A].Col;
      while (B<Cells.Count) and (Cells[B].Row<=Cells[B-1].Row+1) do
      begin
        Last:=Max(Last,Cells[B].Col);
        Inc(B);
      end;
      SetLength(Used,Last+1);
      FillChar(Used[0],Length(Used)*SizeOf(Integer),0);
      for I:=A to B-1 do Used[Cells[I].Col]:=1;
      Band.Clear;
      for J:=1 to Last do
        if Used[J]<>0 then
        begin
          if Used[J-1]=0 then Band.Add(TList<TSheetCell>.Create);
          Used[J]:=Band.Count;
        end;
      for I:=A to B-1 do
        Band[Used[Cells[I].Col]-1].Add(Cells[I]);
      for Part in Band do Blocks.Add(Part.ToArray);
      A:=B;
    end;
    result:=Blocks.ToArray;
  finally
    Band.Free;
    Blocks.Free;
  end;
end;

function TXlsxReader.ReadSheet(const Path:string):TSheetBlocks;
var XML:TXmlEngine;
    Cells:TList<TSheetCell>;
    Cell:TSheetCell;
    I,J,K:Integer;
    Ref:string;
begin
  XML:=Parse(Path);
  Cells:=TList<TSheetCell>.Create;
  try
    Cell.Row:=0;
    for I:=0 to XML.Count-1 do
    begin
      XML.Item(I);
      if XML.LocalName='sheetData' then
        for J:=0 to XML.Count-1 do
        begin
          XML.Item(J);
          if XML.LocalName='row' then
          begin
            Cell.Row:=StrToIntDef(XML.GetAttribute('r'),Cell.Row+1);
            Cell.Col:=0;
            for K:=0 to XML.Count-1 do
            begin
              XML.Item(K);
              if XML.LocalName='c' then
              begin
                Ref:=XML.GetAttribute('r');
                if Length(Ref)>10 then raise EExcelException.Create('Invalid XLSX cell reference');
                if Ref='' then Inc(Cell.Col)
                else Cell.Col:=ColNameToIndex(Ref)+1;
                if (Cell.Col<1) or (Cell.Col>16384) or
                   (Cell.Row<1) or (Cell.Row>1048576) then
                  raise EExcelException.Create('Invalid XLSX cell reference');
                if ReadCell(XML,Cell) then Cells.Add(Cell);
              end;
              XML.Parent;
            end;
          end;
          XML.Parent;
        end;
      XML.Parent;
    end;
    result:=SplitBlocks(Cells);
  finally
    Cells.Free;
    XML.Free;
  end;
end;

procedure TXlsxReader.Read(const OnSheet:TProc<string,TSheetBlocks>);
var Links:TDictionary<string,string>;
    XML:TXmlEngine;
    I,J:Integer;
    Path,ID:string;
begin
  ReadStrings;
  ReadStyles;
  Links:=TDictionary<string,string>.Create;
  try
    XML:=Parse('xl/_rels/workbook.xml.rels');
    try
      for I:=0 to XML.Count-1 do
      begin
        XML.Item(I);
        if (XML.LocalName='Relationship') and XML.GetAttribute('Type').EndsWith('/worksheet') and
           not SameText(XML.GetAttribute('TargetMode'),'External') then
        begin
          Path:=XML.GetAttribute('Target');
          if Path.StartsWith('/') then Delete(Path,1,1) else Path:='xl/'+Path;
          Links.Add(XML.GetAttribute('Id'),Path);
        end;
        XML.Parent;
      end;
    finally
      XML.Free;
    end;

    XML:=Parse('xl/workbook.xml');
    try
      for I:=0 to XML.Count-1 do
      begin
        XML.Item(I);
        if XML.LocalName='workbookPr' then
          Date1904:=(XML.GetAttribute('date1904')='1') or SameText(XML.GetAttribute('date1904'),'true')
        else if XML.LocalName='sheets' then
          for J:=0 to XML.Count-1 do
          begin
            XML.Item(J);
            if XML.LocalName='sheet' then
            begin
              ID:=XML.GetAttribute('r:id');
              if Links.TryGetValue(ID,Path) then
                OnSheet(XML.GetAttribute('name'),ReadSheet(Path));
            end;
            XML.Parent;
          end;
        XML.Parent;
      end;
    finally
      XML.Free;
    end;
  finally
    Links.Free;
  end;
end;

function MakeTable(const Cells:TArray<TSheetCell>; const AName:string):TDataItem;
var First,Last,Left,Right,I,J,R,Width:Integer;
    Cell:TSheetCell;
    Header:Boolean;
    Names:TArray<string>;
    Kinds:TArray<TDataKind>;
    Kind:TDataKind;
    Field:TDataItem;
begin
  First:=Cells[0].Row;
  Last:=First;
  Left:=Cells[0].Col;
  Right:=Left;
  Header:=True;
  for Cell in Cells do
  begin
    Last:=Max(Last,Cell.Row);
    Left:=Min(Left,Cell.Col);
    Right:=Max(Right,Cell.Col);
    if (Cell.Row=First) and (Cell.Kind<>scText) then Header:=False;
  end;
  Header:=Header and (First<Last);
  Width:=Right-Left+1;
  if Int64(Width)*(Last-First+1)>5000000 then
    raise EExcelException.Create('Spreadsheet table too large');
  SetLength(Names,Width);
  SetLength(Kinds,Width);
  for J:=0 to Width-1 do Kinds[J]:=dkUnknown;
  for Cell in Cells do
  begin
    J:=Cell.Col-Left;
    if Header and (Cell.Row=First) then
      Names[J]:=Cell.Text
    else
    begin
      case Cell.Kind of
        scNumber: Kind:=dkDouble;
        scBoolean: Kind:=dkBoolean;
        scDate: Kind:=dkDateTime;
      else
        Kind:=dkText;
      end;
      if Kinds[J]=dkUnknown then Kinds[J]:=Kind
      else if Kinds[J]<>Kind then Kinds[J]:=dkText;
    end;
  end;
  if Header then Inc(First);
  result:=TDataItem.Create(True);
  try
    result.Name:=AName;
    for J:=0 to Width-1 do
    begin
      if Names[J].Trim='' then Names[J]:=ColIndexToName(J+Left);
      if Kinds[J]=dkUnknown then Kinds[J]:=dkText;
      result.Items.Add(result.Items.UniqueName(Names[J]),Kinds[J]);
    end;
    result.Resize(Last-First+1);
    for J:=0 to Width-1 do
    begin
      Field:=result.Items[J];
      for I:=0 to Field.Count-1 do Field.Missing[I]:=True;
    end;
    for Cell in Cells do
    begin
      R:=Cell.Row-First;
      if R<0 then Continue;
      Field:=result.Items[Cell.Col-Left];
      Field.Missing[R]:=False;
      case Field.Kind of
        dkDouble: Field.DoubleData[R]:=Cell.Number;
        dkBoolean: Field.BooleanData[R]:=Cell.Number<>0;
        dkDateTime: Field.DateTimeData[R]:=Cell.Number;
      else
        Field.TextData[R]:=Cell.Text;
      end;
    end;
  except
    result.Free;
    raise;
  end;
end;

function BuildSheet(const Name:string; const Blocks:TSheetBlocks):TDataItem;
var Block:TArray<TSheetCell>;
    Child:TDataItem;
begin
  if Length(Blocks)=1 then Exit(MakeTable(Blocks[0],Name));
  result:=TDataItem.Create(False);
  try
    result.Name:=Name;
    for Block in Blocks do
    begin
      Child:=MakeTable(Block,ColIndexToName(Block[0].Col)+IntToStr(Block[0].Row));
      result.Items.Add(Child);
    end;
  except
    result.Free;
    raise;
  end;
end;

class function TBIExcelXLSX.ImportSheetText(const Text,Name:string):TDataItem;
var Cells:TList<TSheetCell>;
    Cell:TSheetCell;
    Value:TStringBuilder;
    Quoted:Boolean;
    I:Integer;
    Ch:Char;
    FS:TFormatSettings;

  procedure FinishCell;
  var S:string;
      Stamp:TDateTime;
  begin
    if Value.Length=0 then Exit;
    Cell.Text:=Value.ToString;
    Value.Clear;
    S:=Cell.Text.Trim;
    if S='' then Exit;

    Cell.Kind:=scText;
    Cell.Number:=0;
    if SameText(S,'true') or SameText(S,'false') then
    begin
      Cell.Kind:=scBoolean;
      Cell.Number:=Ord(SameText(S,'true'));
    end
    else if CharInSet(S[1],['0'..'9','-','+','.',',']) then
    begin
      // Keep codes with leading zeroes and long identifiers as text.
      if ((Length(S)>1) and (S[1]='0') and CharInSet(S[2],['0'..'9'])) or
         ((Length(S)>15) and (S.Trim(['0','1','2','3','4','5','6','7','8','9'])='')) then
      begin
        Cells.Add(Cell);
        Exit;
      end;
      if S.Contains(',') and not S.Contains('.') then FS.DecimalSeparator:=','
      else FS.DecimalSeparator:='.';
      if TryStrToFloat(S,Cell.Number,FS) then Cell.Kind:=scNumber
      else if TDateTimeExpression.TryParse(S,Stamp) then
      begin
        Cell.Kind:=scDate;
        Cell.Number:=Stamp;
      end;
    end;
    Cells.Add(Cell);
  end;

begin
  Cells:=TList<TSheetCell>.Create;
  Value:=TStringBuilder.Create;
  try
    FS:=TFormatSettings.Invariant;
    Cell.Row:=1;
    Cell.Col:=1;
    Quoted:=False;
    I:=1;
    if (Text<>'') and (Text[1]=#$FEFF) then Inc(I);
    while I<=Length(Text) do
    begin
      Ch:=Text[I];
      if Quoted then
      begin
        if Ch<>'"' then Value.Append(Ch)
        else if (I<Length(Text)) and (Text[I+1]='"') then
        begin
          Value.Append('"');
          Inc(I);
        end
        else Quoted:=False;
      end
      else if (Ch='"') and (Value.Length=0) then Quoted:=True
      else if CharInSet(Ch,[#9,#10,#13]) then
      begin
        FinishCell;
        if Ch=#9 then Inc(Cell.Col)
        else
        begin
          if (Ch=#13) and (I<Length(Text)) and (Text[I+1]=#10) then Inc(I);
          Inc(Cell.Row);
          Cell.Col:=1;
        end;
        if (Cell.Col>16384) or (Cell.Row>1048577) then
          raise EExcelException.Create('Spreadsheet selection too large');
      end
      else Value.Append(Ch);
      Inc(I);
    end;
    FinishCell;
    result:=BuildSheet(Name,SplitBlocks(Cells));
  finally
    Value.Free;
    Cells.Free;
  end;
end;

function TBIExcelXLSX.DoImportStream(const AExtension:string; const AStream:TStream):TDataArray;
var Reader:TXlsxReader;
    Sheets:TObjectList<TDataItem>;
begin
  Reader:=TXlsxReader.Create(AStream);
  Sheets:=TObjectList<TDataItem>.Create;
  try
    Reader.Read(
      procedure(Name:string; Blocks:TSheetBlocks)
      begin
        if Length(Blocks)>0 then Sheets.Add(BuildSheet(Name,Blocks));
      end);
    if Sheets.Count=0 then raise EExcelException.Create('No worksheet data');
    result:=TDataArray(Sheets.ToArray);
    Sheets.OwnsObjects:=False;
  finally
    Sheets.Free;
    Reader.Free;
  end;
end;

function TBIExcelXLSX.DoImportFile(const FileName:string):TDataArray;
var Stream:TFileStream;
begin
  Stream:=TFileStream.Create(FileName,fmOpenRead or fmShareDenyWrite);
  try
    result:=DoImportStream('.xlsx',Stream);
  finally
    Stream.Free;
  end;
end;

function RowIndexFromRef(const ACellRef: String): Integer; // A12 -> 12
var
  I: Integer;
begin
  for I := 1 to Length(ACellRef) do
    if CharInSet(ACellRef[I], ['0'..'9']) then
      Exit(StrToIntDef(Copy(ACellRef, I, MaxInt), 0));
  Result := 0;
end;

procedure ParseRangeBounds(const ARange: String; out MinCol, MinRow, MaxCol, MaxRow: Integer);
var
  Parts: TArray<String>;
  CleanRange: String;
begin
  MinCol := 1;
  MinRow := 1;
  MaxCol := MaxInt;
  MaxRow := MaxInt;

  CleanRange := ARange.Replace('$', '').Trim;
  if CleanRange = '' then
    Exit;

  Parts := CleanRange.Split([':']);
  if Length(Parts) >= 1 then
  begin
    MinCol := Max(1, ColNameToIndex(Parts[0]));
    MinRow := Max(1, RowIndexFromRef(Parts[0]));
  end;

  if Length(Parts) >= 2 then
  begin
    MaxCol := ColNameToIndex(Parts[1]);
    MaxRow := RowIndexFromRef(Parts[1]);
    if MaxCol <= 0 then MaxCol := MaxInt;
    if MaxRow <= 0 then MaxRow := MaxInt;
  end
  else
  begin
    MaxCol := MinCol;
    MaxRow := MinRow;
  end;
end;

procedure AddStringToZip(AZip: TZipFile; const AArchivePath, AContent: String);
var
  Bytes: TBytes;
  Stream: TBytesStream;
begin
  Bytes := TEncoding.UTF8.GetBytes(AContent);
  Stream := TBytesStream.Create(Bytes);
  try
    AZip.Add(Stream, AArchivePath);
  finally
    Stream.Free;
  end;
end;

type
  TXlsxSheetInfo = record
    Name: String;
    RelId: String;
    TargetPath: String;
  end;

  TSheetGrid = class
  private
    // Row -> (Col -> XML cell snippet)
    FRows: TObjectDictionary<Integer, TDictionary<Integer, String>>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure SetStringCell(const ARow, ACol: Integer; const AValue: String);
    procedure SetNumberCell(const ARow, ACol: Integer; const AValue: Double; const AFS: TFormatSettings);
    function ToXml: String;
  end;

constructor TSheetGrid.Create;
begin
  inherited Create;
  FRows := TObjectDictionary<Integer, TDictionary<Integer, String>>.Create([doOwnsValues]);
end;

destructor TSheetGrid.Destroy;
begin
  FRows.Free;
  inherited;
end;

procedure TSheetGrid.SetStringCell(const ARow, ACol: Integer; const AValue: String);
var
  RowDict: TDictionary<Integer, String>;
  CellRef: String;
begin
  if not FRows.TryGetValue(ARow, RowDict) then
  begin
    RowDict := TDictionary<Integer, String>.Create;
    FRows.Add(ARow, RowDict);
  end;
  CellRef := ColIndexToName(ACol) + IntToStr(ARow);
  RowDict.AddOrSetValue(ACol, Format('<c r="%s" t="inlineStr"><is><t>%s</t></is></c>',
    [CellRef, EscapeXml(AValue)]));
end;

procedure TSheetGrid.SetNumberCell(const ARow, ACol: Integer; const AValue: Double; const AFS: TFormatSettings);
var
  RowDict: TDictionary<Integer, String>;
  CellRef: String;
begin
  if not FRows.TryGetValue(ARow, RowDict) then
  begin
    RowDict := TDictionary<Integer, String>.Create;
    FRows.Add(ARow, RowDict);
  end;
  CellRef := ColIndexToName(ACol) + IntToStr(ARow);
  RowDict.AddOrSetValue(ACol, Format('<c r="%s"><v>%s</v></c>',
    [CellRef, FloatToStr(AValue, AFS)]));
end;

function TSheetGrid.ToXml: String;
var
  SB: TStringBuilder;
  RowKeys, ColKeys: TArray<Integer>;
  R, C: Integer;
  RowDict: TDictionary<Integer, String>;
begin
  SB := TStringBuilder.Create;
  try
    SB.AppendLine('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
    SB.AppendLine('<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">');
    SB.AppendLine('<sheetData>');

    RowKeys := FRows.Keys.ToArray;
    TArray.Sort<Integer>(RowKeys);

    for R in RowKeys do
    begin
      RowDict := FRows[R];
      SB.AppendFormat('<row r="%d">', [R]);

      ColKeys := RowDict.Keys.ToArray;
      TArray.Sort<Integer>(ColKeys);
      for C in ColKeys do
        SB.Append(RowDict[C]);

      SB.AppendLine('</row>');
    end;

    SB.AppendLine('</sheetData>');
    SB.AppendLine('</worksheet>');
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

{ TBIXLSXEngine }

class procedure TBIXLSXEngine.SaveToStream(const AData: TDataItem; const AStream: TStream);
type
  TExportSheet = record
    Name: String;
    Xml: String;
  end;

var
  Sheets: TList<TExportSheet>;
  UsedSheetNames: TDictionary<String, Integer>;
  InvariantFS: TFormatSettings;

  function CorrectSheetName(const S: String): String;
  var
    BaseName, Candidate: String;
    Counter: Integer;
  begin
    if S = '' then
      BaseName := 'Sheet1'
    else
      BaseName := S;

    // Strip characters forbidden by Excel in worksheet tab names: \ / ? * [ ] :
    BaseName := BaseName.Replace('\', '_').Replace('/', '_').Replace('?', '_')
                        .Replace('*', '_').Replace('[', '_').Replace(']', '_')
                        .Replace(':', '_');

    if Length(BaseName) > 31 then
      BaseName := Copy(BaseName, 1, 31);

    Candidate := BaseName;
    Counter := 2;
    while UsedSheetNames.ContainsKey(UpperCase(Candidate)) do
    begin
      Candidate := Copy(BaseName, 1, 31 - Length(IntToStr(Counter)) - 1) + '_' + IntToStr(Counter);
      Inc(Counter);
    end;

    UsedSheetNames.Add(UpperCase(Candidate), 1);
    Result := Candidate;
  end;

  function CalcLevels(const AItem: TDataItem): Integer;
  var
    tmp: TDataItem;
    tmpCount: Integer;
  begin
    if AItem.AsTable then
    begin
      Result := 1;
      for tmp in AItem.Items.AsArray do
        if tmp.AsTable then
        begin
          tmpCount := CalcLevels(tmp) + 1;
          if tmpCount > Result then
            Result := tmpCount;
        end;
    end
    else
      Result := 0;
  end;

  procedure AddValues(const AGrid: TSheetGrid; const AItem: TDataItem; const FirstRow, ACol: Integer);
  var
    t: TLoopInteger;
  begin
    for t := 0 to AItem.Count - 1 do
      if not AItem.Missing[t] then
      begin
        if AItem.Kind.IsNumeric then
           AGrid.SetNumberCell(FirstRow + t, ACol, AItem.NumberAt(t), InvariantFS)
        else
        if AItem.Kind=TDataKind.dkBoolean then
           AGrid.SetNumberCell(FirstRow + t, ACol, Ord(AItem.BooleanData[t]), InvariantFS)
        else
           AGrid.SetStringCell(FirstRow + t, ACol, AItem.DataToString(t));
      end;
  end;

  procedure AddTable(const AItem: TDataItem);
  var
    Grid: TSheetGrid;
    SheetRec: TExportSheet;
    FirstRow, tmpRow, t: Integer;
    tt: TLoopInteger;
    tmp, tmpData: TDataItem;
  begin
    SheetRec.Name := CorrectSheetName(AItem.Name);
    Grid := TSheetGrid.Create;
    try
      FirstRow := CalcLevels(AItem) + 1;

      for t := 0 to AItem.Items.Count - 1 do
      begin
        tmp := AItem.Items[t];
        tmpData := tmp;
        tmpRow := 1;

        repeat
          Grid.SetStringCell(tmpRow, 1 + t, tmp.Name);

          if tmp.AsTable then
          begin
            tmpData := tmp;
            if tmp.Items.Count > 0 then
            begin
              tmp := tmp.Items[0];
              Inc(tmpRow);
            end;
          end;
        until not tmp.AsTable;

        if tmpData.AsTable then
          for tt := 0 to tmpData.Items.Count - 1 do
          begin
            Grid.SetStringCell(tmpRow, 1 + t + tt, tmpData.Items[tt].Name);
            AddValues(Grid, tmpData.Items[tt], FirstRow, 1 + t + tt);
          end
        else
          AddValues(Grid, tmpData, FirstRow, 1 + t);
      end;

      SheetRec.Xml := Grid.ToXml;
      Sheets.Add(SheetRec);
    finally
      Grid.Free;
    end;
  end;

  procedure AddColumn(const AItem: TDataItem);
  var
    Grid: TSheetGrid;
    SheetRec: TExportSheet;
  begin
    SheetRec.Name := CorrectSheetName(AItem.Name);
    Grid := TSheetGrid.Create;
    try
      AddValues(Grid, AItem, 1, 1);
      SheetRec.Xml := Grid.ToXml;
      Sheets.Add(SheetRec);
    finally
      Grid.Free;
    end;
  end;

  procedure AddData(const AItem: TDataItem);
  var
    tmp: TDataItem;
  begin
    if AItem.AsTable then
      AddTable(AItem)
    else if AItem.Kind = TDataKind.dkUnknown then
    begin
      for tmp in AItem.Items.AsArray do
        AddData(tmp);
    end
    else
      AddColumn(AItem);
  end;

var
  Zip: TZipFile;
  ContentTypesSB, WorkbookSB, WorkbookRelsSB: TStringBuilder;
  I: Integer;
  RelsXml: String;
  EmptyGrid: TSheetGrid;
  EmptySheet: TExportSheet;
begin
  InvariantFS := TFormatSettings.Invariant;
  Sheets := TList<TExportSheet>.Create;
  UsedSheetNames := TDictionary<String, Integer>.Create;
  try
    if AData <> nil then
      AddData(AData);

    // Excel requires at least one worksheet in a valid workbook
    if Sheets.Count = 0 then
    begin
      EmptySheet.Name := CorrectSheetName('Sheet1');
      EmptyGrid := TSheetGrid.Create;
      try
        EmptySheet.Xml := EmptyGrid.ToXml;
      finally
        EmptyGrid.Free;
      end;
      Sheets.Add(EmptySheet);
    end;

    ContentTypesSB := TStringBuilder.Create;
    WorkbookSB := TStringBuilder.Create;
    WorkbookRelsSB := TStringBuilder.Create;
    Zip := TZipFile.Create;
    try
      ContentTypesSB.Append('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
      ContentTypesSB.Append('<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">');
      ContentTypesSB.Append('<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>');
      ContentTypesSB.Append('<Default Extension="xml" ContentType="application/xml"/>');
      ContentTypesSB.Append('<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>');

      WorkbookSB.Append('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
      WorkbookSB.Append('<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">');
      WorkbookSB.Append('<sheets>');

      WorkbookRelsSB.Append('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
      WorkbookRelsSB.Append('<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">');

      RelsXml :=
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' +
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>' +
        '</Relationships>';

      Zip.Open(AStream, zmWrite);
      AddStringToZip(Zip, '_rels/.rels', RelsXml);

      for I := 0 to Sheets.Count - 1 do
      begin
        ContentTypesSB.AppendFormat(
          '<Override PartName="/xl/worksheets/sheet%d.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>',
          [I + 1]);

        WorkbookSB.AppendFormat(
          '<sheet name="%s" sheetId="%d" r:id="rId%d"/>',
          [EscapeXml(Sheets[I].Name), I + 1, I + 1]);

        WorkbookRelsSB.AppendFormat(
          '<Relationship Id="rId%d" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet%d.xml"/>',
          [I + 1, I + 1]);

        AddStringToZip(Zip, Format('xl/worksheets/sheet%d.xml', [I + 1]), Sheets[I].Xml);
      end;

      ContentTypesSB.Append('</Types>');
      WorkbookSB.Append('</sheets></workbook>');
      WorkbookRelsSB.Append('</Relationships>');

      AddStringToZip(Zip, '[Content_Types].xml', ContentTypesSB.ToString);
      AddStringToZip(Zip, 'xl/workbook.xml', WorkbookSB.ToString);
      AddStringToZip(Zip, 'xl/_rels/workbook.xml.rels', WorkbookRelsSB.ToString);

      Zip.Close;
    finally
      Zip.Free;
      WorkbookRelsSB.Free;
      WorkbookSB.Free;
      ContentTypesSB.Free;
    end;
  finally
    UsedSheetNames.Free;
    Sheets.Free;
  end;
end;

class procedure TBIXLSXEngine.SaveToFile(const AData: TDataItem; const AFileName: String);
var FS: TFileStream;
begin
  FS := TFileStream.Create(AFileName, fmCreate);
  try
    SaveToStream(AData, FS);
  finally
    FS.Free;
  end;
end;

initialization
  TBIExcelExport.Engine:=TBIXLSXEngine;
  // Extension lookup uses the first match. Keep the legacy handler for .xls.
  TBIFileImporters.UnRegisterClass(TBIExcel);
  TBIFileImporters.RegisterClass(TBIExcelXLSX);
  TBIFileImporters.RegisterClass(TBIExcel);
finalization
  TBIExcelExport.Engine:=TBIExcelEngine;
  TBIFileImporters.UnRegisterClass(TBIExcelXLSX);
end.
