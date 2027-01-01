{*********************************************}
{  TeeBI Software Library                     }
{  SQL Language support                       }
{  Copyright (c) 2015-2026 by Steema Software }
{  All Rights Reserved                        }
{*********************************************}
unit BI.SQL;

interface

uses
  {System.}Classes, BI.Arrays, BI.DataItem, BI.DataSource, BI.Summary,
  BI.Expression, BI.Persist, BI.Expressions, BI.Arrays.Strings;

type
  ESQLParser=class(EBIException);

  TGetDataProc=
    {$IFDEF FPC}
    procedure(const AName:String; out AData:TDataItem) of object;
    {$ELSE}
    reference to procedure(const AName:String; out AData:TDataItem);
    {$ENDIF}

  // Converts an SQL string to its equivalent query (TDataSelect) or
  // summary (TSummary) object instance
  TSQLParser=class
  private
    FData : TDataItem;
    FError : TBIErrorProc;
    FOnGetData : TGetDataProc;
    FText : String;
    IAliasData : TDataItem;
    IAliasItems : TDataCursorItems;
    ScalarSQL : TTextArray;
    ScalarPrefix : String;

    ILength,
    IPos : Integer;

    function ExtractScalars(const S:String):String;
    function ScalarExpression(const SQL:String):TExpression;
    function CallDoError(const Sender:TObject; const Error:String):Boolean;
    class function DataOf(const AParent:TDataItem; const AData:String;
                          out AExp:TExpression):TDataItem; static;
    procedure DoError(const AError:String);
    function EndOfText:Boolean;
    function ErrorProc(const APos:Integer; const AMessage:String):Boolean;
    function GetExpression: String;
    function GetExpressions:TTextArray;
    class function IgnoreError(const Sender:TObject; const Error:String):Boolean;
    function NextIdent:String;
    function Optional(const AText:String):Boolean;
    function ParseWhere(const AData:TDataItem; const AWhere:String;
                        const SelectItems:TDataCursorItems=nil):TExpression;
    function ResolveWithAliases(const S:String; IsFunction:Boolean):TExpression;
    function ParseWithAliases(const AData:TDataItem; const Expression:String;
                              const SelectItems:TDataCursorItems):TExpression;
    procedure SkipDelimiters;

    {$IFDEF FPC}
    function SkipError(const APos:Integer; const AMessage:String):Boolean;
    {$ELSE}
    class function SkipError(const APos:Integer; const AMessage:String):Boolean; static;
    {$ENDIF}
  protected
    class function DataFromString(const AData:TDataItem; const S:String):TDataItem; static;
  public
    Constructor Create(const AData:TDataItem; const AText:String);

    function Calculate(const ErrorProc:TBIErrorProc=nil):TDataItem;
    class var DisableRemoteFiles:Boolean;
    class function ReadTable(const FileName:String; const Query:String=''):TDataItem; static;
    class function DataFrom(const AProvider:TDataProvider): TDataItem; static;

    class function FindAggregate(var S:String; out Agg:TAggregate):Boolean; static;
    class function FindGroupByPart(var S:String; out APart:TDateTimePart):Boolean; static;
    class function GetFunction(var S:String; out AFunc:String):Boolean; static;
    class function FilterExpression(const S:String):String; static;

    function Parse(const ErrorProc:TBIErrorProc=nil):TDataProvider;

    class function NormalizeExpression(const S:String):String; static;
    class procedure Project(const Summary:TSummary; const Rows,AData:TDataItem); static;
    class procedure ParseSort(const AData:TDataItem; var ASort:TSortItems; const AOrder:TTextArray;
                              const SQL:Boolean=False;
                              const Error:TBIErrorProc=nil;
                              const SelectItems:TDataCursorItems=nil;
                              const AllowExpressions:Boolean=False); static;

    class function StringToData(const AData:TDataItem; const S:String; const ErrorProc:TBIErrorProc=nil):TDataItem; static;

    property OnGetData:TGetDataProc read FOnGetData write FOnGetData;
  end;

  // Converts a query (TDataSelect) or summary (TSummary) object instance into
  // its equivalent SQL string
  TBISQL=record
  private
    class function FilterOf(const AFilter:TExpression):String; static;

    // Return the "equivalent" SQL script:
    class function From(const ASelect:TDataSelect):String; overload; static;

    // Return the "equivalent" SQL script:
    class function From(const ASummary:TSummary):String; overload; static;

    class function From(const AMain:TDataItem; const AData:TDataArray):String; overload; static;

    class function FromItems(const AMain:TDataItem; const AData:TDataArray):TDataArray; static;

    class function FromWhereFilter(const AMain:TDataItem;
                                   const AFilter:TExpression;
                                   const AData:TDataArray): String; static;

    class function Where(const AMain:TDataItem; const AData:TDataArray):String; static;
  public
    // Return the "equivalent" SQL script:
    class function From(const AProvider:TDataProvider):String; overload; static;

    // Parse SQL syntax, execute and return result
    class function From(const AData:TDataItem; const SQL:String;
                        const GetData:TGetDataProc=nil;
                        const ErrorProc:TBIErrorProc=nil):TDataItem; overload; static;

    // Parse SQL syntax and return provider
    class function ProviderFrom(const AData:TDataItem; const SQL:String;
                        const GetData:TGetDataProc=nil;
                        const ErrorProc:TBIErrorProc=nil):TDataProvider; overload; static;

    // Return SQL from AData Provider:
    class function From(const AData:TDataItem):String; overload; static;

    // Executes a query from SQL-like parameters, and returns the output data item
    class function QueryOf(const AData:TDataItem; const AQuery,AFilter,ADistinct: String): TDataItem; static;

    // Executes a summary-only query from SQL-like parameters, and returns the output data item
    class function SummaryOf(const AData:TDataItem; const ASummary,AHaving,AFilter: String): TDataItem; static;
  end;

  TBISQLSource=class(TBIFileSource)
  protected
    function DoImportFile(const FileName:String):TDataArray; override;
  public
    function Import(const Strings:TStrings):TDataArray; override;
    class function FileFilter: TFileFilters; override;
    class function Supports(const Extension: String): Boolean; override;
  end;

implementation

uses
  {$IFDEF FPC}
  BI.FPC,
  {$ENDIF}
  BI.CSV, BI.JSON, BI.Markdown, BI.XMLData, BI.Convert, BI.Compression,
  {$IFNDEF TEEBI_HEADLESS}BI.Html,{$ENDIF}
  {$IFNDEF FPC}BI.GIS, BI.Excel.XLSX, BI.PDF, System.IOUtils, BI.Web,{$ELSE}fphttpclient, opensslsockets, zipper,{$ENDIF}
  {System.}SysUtils, {System.}Variants, BI.Languages.English, BI.Query;

function Tabular(const Reader:TBIFileSourceClass):Boolean;
begin
  Result:=((Reader=TBIINI) or (Reader=TBIYAML) or (Reader=TBITOML) or
            (Reader=TBICSV) or (Reader=TBIJSON) or (Reader=TBIXML) or
            (Reader=TBIMarkdown) {$IFNDEF TEEBI_HEADLESS}or (Reader=TBIHTML){$ENDIF}
            {$IFNDEF FPC}or (Reader=TBIGeoJSON) or (Reader=TBIExcelXLSX) or (Reader=TPDFSource){$ENDIF});
end;

// Select from the importer's original array before FromData unwraps singletons.
function ReadSelectedTable(const Reader:TBIFileSourceClass;
                           const FileName,Selector:String):TDataItem;
var Source:TBIFileSource;
    Tables:TDataArray;
    {$IFNDEF TEEBI_HEADLESS}
    Lines:TStrings;
    {$ENDIF}
    I,Index:Integer;
begin
  Source:=Reader.Create;
  try
    {$IFNDEF TEEBI_HEADLESS}
    // TBITextSource.ImportFile renames a single table after the file.
    if Source is TBIHTML then
    begin
      Lines:=TBITextSource.StringsFrom(FileName);
      try
        Tables:=TBIHTML(Source).Import(Lines);
      finally
        Lines.Free;
      end;
    end
    else
    {$ENDIF}
      Tables:=Source.ImportFile(FileName);
    try
      Index:=-1;
      for I:=0 to High(Tables) do
        if SameText(Tables[I].Name,Selector) then
        begin
          if Index>=0 then raise ESQLParser.Create('Ambiguous table: '+Selector);
          Index:=I;
        end;
      // HTML tables may have neither an id nor a name.
      if (Index<0) and not SameText(ExtractFileExt(FileName),'.xlsx') then
        for I:=0 to High(Tables) do
          if SameText(Selector,'Table'+IntToStr(I+1)) then Index:=I;
      if Index<0 then raise ESQLParser.Create('Worksheet or table not found: '+Selector);
      if not Tables[Index].AsTable then
         raise ESQLParser.Create('Expected a single table in worksheet: '+Selector);
      Result:=Tables[Index];
      Tables[Index]:=nil;
    finally
      Tables.FreeAll;
    end;
  finally
    Source.Free;
  end;
end;

function ReadSingleTable(const FileName:String; const Selector:String=''):TDataItem;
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
    if not Tabular(Reader) then
       raise ESQLParser.Create('Unsupported file type: '+Ext);
    if Selector<>'' then Exit(ReadSelectedTable(Reader,FileName,Selector));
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


procedure AppendTable(const Dest,Source:TDataItem; const Path:String);
var I,J,Offset:Integer;
    A,B:TDataItem;
    Kind:TDataKind;
begin
  Offset:=Dest.Count;
  for I:=0 to Source.Items.Count-1 do
  begin
    A:=Source.Items[I];
    B:=Dest.Items.Find(A.Name);
    if B=nil then
    begin
      B:=Dest.Items.Add(A.Name,A.Kind);
      B.Resize(Offset);
      for J:=0 to Offset-1 do B.Missing[J]:=True;
    end
    else if A.Kind<>B.Kind then
    begin
      if (A.Kind in [dkInt32,dkInt64]) and (B.Kind in [dkInt32,dkInt64]) then
         Kind:=dkInt64
      else if (A.Kind in [dkInt32..dkExtended]) and (B.Kind in [dkInt32..dkExtended]) then
         Kind:=dkDouble
      else
         raise ESQLParser.Create('Incompatible column '+A.Name+' in '+Path);
      if not TDataKindConvert.Convert(A,Kind) or not TDataKindConvert.Convert(B,Kind) then
         raise ESQLParser.Create('Cannot convert column '+A.Name+' in '+Path);
    end;
  end;

  Dest.Resize(Offset+Source.Count);
  for I:=0 to Dest.Items.Count-1 do
  begin
    B:=Dest.Items[I];
    A:=Source.Items.Find(B.Name);
    for J:=0 to Source.Count-1 do
        if A=nil then B.Missing[Offset+J]:=True
        else B.CopyFrom(Offset+J,A,J);
  end;
end;

// Only explicit identifiers request provenance. Ignore quoted paths and SQL literals.
function SourceFields(const SQL:String):String;
var I,First:Integer;
    Quoted:Boolean;
begin
  Result:='';
  if Pos('_',SQL)=0 then Exit;
  Quoted:=False;
  I:=1;
  while I<=Length(SQL) do
  begin
    if SQL[I]='''' then Quoted:=not Quoted;
    if not Quoted and CharInSet(SQL[I],['a'..'z','A'..'Z','_','0'..'9']) then
    begin
      First:=I;
      repeat Inc(I) until (I>Length(SQL)) or not CharInSet(SQL[I],['a'..'z','A'..'Z','_','0'..'9']);
      if SQL[First]='_' then Result:=Result+' '+LowerCase(Copy(SQL,First,I-First))+' ';
    end
    else Inc(I);
  end;
end;

procedure AddOrigin(const Data:TDataItem; const Fields,Path,Archive,URL:String);

  procedure Add(const Name,Value:String);
  var Col:TDataItem;
      I:Integer;
  begin
    if (Pos(' '+Name+' ',Fields)=0) or (Data.Items.Find(Name)<>nil) then Exit;
    if Name='_row_number' then Col:=Data.Items.Add(Name,dkInt32)
    else Col:=Data.Items.Add(Name,dkText);
    Col.Resize(Data.Count);
    for I:=0 to Data.Count-1 do
      if Name='_row_number' then Col.Int32Data[I]:=I+1
      else if Value='' then Col.Missing[I]:=True
      else Col.TextData[I]:=Value;
  end;

begin
  Add('_filename',ExtractFileName(Path));
  Add('_filepath',Path);
  Add('_folder',ExtractFileDir(Path));
  Add('_extension',Copy(ExtractFileExt(Path),2,MaxInt));
  Add('_archive',Archive);
  Add('_url',URL);
  Add('_row_number','');
end;

function ReadLocal(const FileName,Fields,Root,Archive,URL:String; const Selector:String=''):TDataItem;

  function ReadPart(const Name:String):TDataItem;
  var Logical:String;
  begin
    Result:=ReadSingleTable(Name,Selector);
    if Fields<>'' then
    try
      Logical:=Copy(Name,Length(Root)+1,MaxInt);
      if (URL<>'') and (Archive='') then
      begin
        Logical:=StringReplace(URL,'/',PathDelim,[rfReplaceAll]);
        if Pos('?',Logical)>0 then SetLength(Logical,Pos('?',Logical)-1);
      end;
      AddOrigin(Result,Fields,Logical,Archive,URL);
    except
      Result.Free;
      raise;
    end;
  end;

var Path,Folder,Mask,Name,Ext:String;
    Recursive:Boolean;
    Files:TStringList;
    Part:TDataItem;
begin
  Path:=StringReplace(FileName,'/',PathDelim,[rfReplaceAll]);
  if DirectoryExists(Path) then
  begin
    Folder:=Path;
    Mask:='';
  end
  else
  begin
    Mask:=ExtractFileName(Path);
    Folder:=ExtractFileDir(Path);
    if (Pos('*',Path)=0) and (Pos('?',Path)=0) then
       Exit(ReadPart(Path));
  end;
  Recursive:=ExtractFileName(Folder)='**';
  if Recursive then Folder:=ExtractFileDir(Folder);
  if Folder='' then Folder:='.';
  Files:=TStringList.Create;
  try
    for Name in TBIFileSource.GetFilesFrom(Folder,Mask,'',Recursive) do
    begin
      Ext:=ExtractFileExt(Name);
      if SameText(Ext,TDataItemPersistence.Extension) or SameText(Ext,TPersistence.Extension) or
         Tabular(TBIFileImporters.GuessExtension(Ext)) then Files.Add(Name);
    end;
    if Files.Count=0 then raise ESQLParser.Create('No matching tables: '+Path);
    Files.CaseSensitive:=True;
    Files.Sort;
    Result:=nil;
    try
      for Name in Files do
      begin
        Part:=ReadPart(Name);
        if Result=nil then Result:=Part
        else
        try
          AppendTable(Result,Part,Name);
        finally
          Part.Free;
        end;
      end;
    except
      Result.Free;
      raise;
    end;
  finally
    Files.Free;
  end;
end;

function DownloadTable(const URL,Folder,Ext:String):String;
var Output:TFileStream;
begin
  if not (SameText(Ext,'.tar') or SameText(Ext,'.tgz') or SameText(Ext,'.gz') or SameText(Ext,'.zip') or SameText(Ext,TDataItemPersistence.Extension) or
          Tabular(TBIFileImporters.GuessExtension(Ext))) then
     raise ESQLParser.Create('Unsupported URL extension: '+Ext);
  Result:=TPath.Combine(Folder,'download'+Ext);
  Output:=TFileStream.Create(Result,fmCreate);
  try
    {$IFDEF FPC}
    TFPHTTPClient.SimpleGet(URL,Output);
    {$ELSE}
    TBIURLSource.DownloadTo(URL,Output);
    {$ENDIF}
  finally
    Output.Free;
  end;
end;

// Ignore the optional embedded filename. Only the source suffix selects a reader.
function ReadGZip(const Path,Fields,Archive,URL:String):TDataItem;
var Folder,Name,Ext,Target:String;
begin
  Name:=ExtractFileName(ChangeFileExt(StringReplace(Archive,'/',PathDelim,[rfReplaceAll]),''));
  Ext:=ExtractFileExt(Name);
  if not Tabular(TBIFileImporters.GuessExtension(Ext)) then
     raise ESQLParser.Create('Unsupported GZIP content: '+Name);
  Folder:=TBIFileSource.TempFolder;
  try
    Target:=TPath.Combine(Folder,'data'+Ext);
    TCompression.ExtractGZip(Path,Target);
    Result:=ReadSingleTable(Target);
    try
      if Fields<>'' then AddOrigin(Result,Fields,Name,Archive,URL);
    except
      Result.Free;
      raise;
    end;
  finally
    TBIFileSource.DeleteFolder(Folder);
  end;
end;

function ReadArchive(const Path,Member,Fields,Archive,URL:String):TDataItem;
var Folder,Temp:String;
    {$IFDEF FPC}
    Zip:TUnZipper;
    I:Integer;
    Entry:String;
    {$ENDIF}
begin
  if (Copy(Member,1,1)='/') or (Pos(':',Member)>0) or
     (Pos('./',Member+'/')>0) or (Pos(' /',Member+'/')>0) then
     raise ESQLParser.Create('Invalid archive member: '+Member);
  Folder:=TBIFileSource.TempFolder;
  try
    if SameText(ExtractFileExt(Path),'.tar') then
       TCompression.ExtractTar(Path,Folder,Member)
    else if not SameText(ExtractFileExt(Path),'.zip') then
    begin
      Temp:=TBIFileSource.TempFolder;
      try
        TCompression.ExtractGZip(Path,TPath.Combine(Temp,'data.tar'));
        TCompression.ExtractTar(TPath.Combine(Temp,'data.tar'),Folder,Member);
      finally
        TBIFileSource.DeleteFolder(Temp);
      end;
    end
    else
    {$IFDEF FPC}
    begin
      Zip:=TUnZipper.Create;
      try
        Zip.FileName:=Path;
        Zip.OutputPath:=IncludeTrailingPathDelimiter(Folder);
        Zip.Examine;
        for I:=0 to Zip.Entries.Count-1 do
        begin
          Entry:=StringReplace(Zip.Entries[I].ArchiveFileName,'\','/',[rfReplaceAll]);
          if (Entry='') or (Entry[1]='/') or (Pos(':',Entry)>0) or
             (Pos('/../','/'+Entry+'/')>0) or Zip.Entries[I].IsLink then
             raise ESQLParser.Create('Invalid ZIP entry: '+Entry);
        end;
        Zip.UnZipAllFiles;
      finally
        Zip.Free;
      end;
    end;
    {$ELSE}
    TCompression.ExtractToFolder(Path,Folder);
    {$ENDIF}
    Result:=ReadLocal(IncludeTrailingPathDelimiter(Folder)+Member,Fields,
                      IncludeTrailingPathDelimiter(Folder),Archive,URL);
  finally
    TBIFileSource.DeleteFolder(Folder);
  end;
end;

class function TSQLParser.ReadTable(const FileName:String; const Query:String):TDataItem;
var Path,Member,Ext,Temp,Fields,URL,Archive:String;
    Remote:Boolean;
    P:Integer;
begin
  Remote:=SameText(Copy(FileName,1,7),'http://') or SameText(Copy(FileName,1,8),'https://');
  Path:=StringReplace(FileName,'\','/',[rfReplaceAll]);
  Member:='';
  P:=Pos('/',Path);
  while P>0 do
  begin
    if Remote and (Pos('?',Path)>0) and (Pos('?',Path)<P) then
    begin
      P:=0;
      Break;
    end;
    Ext:=ExtractFileExt(Copy(Path,1,P-1));
    if (SameText(Ext,'.xlsx') or SameText(Ext,'.html') or SameText(Ext,'.htm')) and
       (Remote or not DirectoryExists(Copy(Path,1,P-1))) then Break;
    if SameText(Ext,'.zip') or SameText(Ext,'.tar') or SameText(Ext,'.tgz') or
       ((P>7) and SameText(Copy(Path,P-7,7),'.tar.gz')) then Break;
    P:=Pos('/',Path,P+1);
  end;
  if P>0 then
  begin
    Member:=Copy(Path,P+1,MaxInt);
    SetLength(Path,P-1);
  end
  else if Remote and (Pos('?',Path)>0) then SetLength(Path,Pos('?',Path)-1);
  Ext:=ExtractFileExt(Path);
  Fields:=SourceFields(Query);
  Archive:=Path;
  URL:='';
  Temp:='';
  try
    if Remote then
    begin
      if DisableRemoteFiles then raise ESQLParser.Create('Remote files are disabled');
      Temp:=TBIFileSource.TempFolder;
      if P=0 then Path:=FileName;
      URL:=Path;
      Path:=DownloadTable(URL,Temp,Ext);
    end;
    if SameText(Ext,'.tar') or SameText(Ext,'.tgz') or SameText(Ext,'.zip') or
       SameText(Copy(Archive,Length(Archive)-6,7),'.tar.gz') then
       Result:=ReadArchive(StringReplace(Path,'/',PathDelim,[rfReplaceAll]),Member,Fields,Archive,URL)
    else if SameText(Ext,'.gz') then Result:=ReadGZip(Path,Fields,Archive,URL)
    else Result:=ReadLocal(Path,Fields,'','',URL,Member);
  finally
    if Temp<>'' then TBIFileSource.DeleteFolder(Temp);
  end;
end;

type
  TSQLCase=class(TTypedParameterExpression)
  protected
    function ResultClass:TExpressionClass; override;
    procedure SetExpression(const Value:TExpression); override;
  public
    class function FromString(const S:String):TParameterExpression; override;
    function ColumnKind:TDataKind; override;
    function ToString:String; override;
    function Value:TData; override;
  end;

  TSQLScalarOp=(soSubstr,soInstr,soReplace,soConcat,soInteger,soReal,soNumeric,soText);
  TSQLScalar=class(TTypedParameterExpression)
  private
    Op:TSQLScalarOp;
  protected
    function ResultClass:TExpressionClass; override;
    procedure SetExpression(const Value:TExpression); override;
  public
    procedure Assign(const Source:TExpression); override;
    class function FromString(const S:String):TParameterExpression; override;
    function ColumnKind:TDataKind; override;
    function ToString:String; override;
    function Value:TData; override;
  end;

  // Evaluate the tested value only once, including for calculated columns.
  TSQLPredicate=class abstract(TParameterExpression)
  protected
    function ResultClass:TExpressionClass; override;
  end;

  TSQLNullTest=class(TSQLPredicate)
  public
    class function FromString(const S:String):TParameterExpression; override;
    function ToString:String; override;
    function Value:TData; override;
  end;

  TSQLLike=class(TSQLPredicate)
  private
    function GeneralValue:TData;
  public
    class function FromString(const S:String):TParameterExpression; override;
    function ToString:String; override;
    function Value:TData; override;
  end;

  TSQLInList=class(TSQLPredicate)
  public
    class function FromString(const S:String):TParameterExpression; override;
    function ToString:String; override;
    function Value:TData; override;
  end;

  TSQLBetween=class(TBetweenExpression)
  private
    function GeneralValue:TData;
  public
    class function FromString(const S:String):TParameterExpression; override;
    function ToString:String; override;
    function Value:TData; override;
  end;

  TSQLDataItemOwner=class(TComponent)
  public
    Data : TDataItem;

    Destructor Destroy; override;
  end;

class function TSQLBetween.FromString(const S:String):TParameterExpression;
begin
  if SameText(S,'SQLBetween') then result:=TSQLBetween.Create
  else result:=nil;
end;

function TSQLPredicate.ResultClass:TExpressionClass;
begin
  result:=TIntegerExpression;
end;

class function TSQLNullTest.FromString(const S:String):TParameterExpression;
begin
  if SameText(S,'SQLNullTest') then result:=TSQLNullTest.Create
  else result:=nil;
end;

function SQLArguments(const Params:TArrayExpression):String;
var I:Integer;
begin
  result:='(';
  if Params<>nil then
     for I:=0 to Params.Count-1 do
     begin
       if I>0 then result:=result+', ';
       result:=result+Params[I].ToString;
     end;
  result:=result+')';
end;

function TSQLNullTest.ToString:String;
begin
  result:='SQLNullTest'+SQLArguments(FParams);
end;

function TSQLNullTest.Value:TData;
var Negated : Boolean;
begin
  if (FParams=nil) or (FParams.Count<>2) then
     raise ESQLParser.Create('Invalid IS NULL expression');
  Negated:=FParams[1].Value<>0;
  result:=Ord(VarIsNull(FParams[0].Value) xor Negated);
end;

class function TSQLLike.FromString(const S:String):TParameterExpression;
begin
  if SameText(S,'SQLLike') then result:=TSQLLike.Create
  else result:=nil;
end;

function TSQLLike.ToString:String;
begin
  result:='SQLLike'+SQLArguments(FParams);
end;

// SQL '_' consumes one Unicode code point, including a UTF-16 surrogate pair.
function NextCodePoint(const S:String; var Position:Integer):Integer;
var LowPart : Integer;
begin
  if Position>Length(S) then Exit(-1);
  result:=Ord(S[Position]);
  Inc(Position);
  if (result>=$D800) and (result<=$DBFF) and (Position<=Length(S)) then
  begin
    LowPart:=Ord(S[Position]);
    if (LowPart>=$DC00) and (LowPart<=$DFFF) then
    begin
      result:=$10000+(result-$D800)*1024+(LowPart-$DC00);
      Inc(Position);
    end;
  end;
end;

const
  ScalarNames:array[TSQLScalarOp] of String=('SUBSTR','INSTR','SQLReplace','SQLConcat',
    'SQLInteger','SQLReal','SQLNumeric','SQLText');

class function TSQLScalar.FromString(const S:String):TParameterExpression;
var K:TSQLScalarOp;
begin
  for K:=Low(TSQLScalarOp) to High(TSQLScalarOp) do
    if SameText(S,ScalarNames[K]) then
    begin
      result:=TSQLScalar.Create;
      TSQLScalar(result).Op:=K;
      Exit;
    end;
  result:=nil;
end;

procedure TSQLScalar.Assign(const Source:TExpression);
begin
  Op:=TSQLScalar(Source).Op;
  inherited;
end;

procedure TSQLScalar.SetExpression(const Value:TExpression);
var N:Integer;
begin
  inherited;
  if FParams=nil then N:=1 else N:=FParams.Count;
  case Op of
    soSubstr: if N in [2,3] then Exit;
    soInstr,soConcat: if N=2 then Exit;
    soReplace: if N=3 then Exit;
  else
    if N=1 then Exit;
  end;
  raise ESQLParser.Create('Invalid argument count for '+ScalarNames[Op]);
end;

function TSQLScalar.ColumnKind:TDataKind;
begin
  case Op of
    soInstr,soInteger: result:=dkInt64;
    soReal,soNumeric: result:=dkDouble;
  else result:=dkText;
  end;
end;

function TSQLScalar.ResultClass:TExpressionClass;
begin
  case ColumnKind of
    dkInt64: result:=TIntegerExpression;
    dkDouble: result:=TFloatExpression;
  else result:=TTextExpression;
  end;
end;

function TSQLScalar.ToString:String;
begin
  result:=ScalarNames[Op]+SQLArguments(FParams);
end;

function CodePointCount(const S:String; const Stop:Integer):Integer;
var P:Integer;
begin
  P:=1;
  result:=0;
  while P<Stop do
  begin
    NextCodePoint(S,P);
    Inc(result);
  end;
end;

function SQLSubstring(const S:String; Start,Size:Int64):String;
var P,First,N:Integer;
begin
  // Use zero-based character offsets until slicing the UTF-16 string.
  N:=CodePointCount(S,Length(S)+1);
  if Start<0 then Inc(Start,N)
  else if Start>0 then Dec(Start)
  else if Size>0 then Dec(Size);
  if Size<0 then
  begin
    if Size < -Start then
    begin
      Size:=Start;
      Start:=0;
    end
    else
    begin
      Inc(Start,Size);
      Size:=-Size;
    end;
  end;
  if Start<0 then
  begin
    Inc(Size,Start);
    Start:=0;
  end;
  if (Start>=N) or (Size<=0) then Exit('');
  P:=1;
  while Start>0 do
  begin
    NextCodePoint(S,P);
    Dec(Start);
  end;
  First:=P;
  while (P<=Length(S)) and (Size>0) do
  begin
    NextCodePoint(S,P);
    Dec(Size);
  end;
  result:=Copy(S,First,P-First);
end;

// SQLite casts the leading numeric part of text. INTEGER stops before
// a decimal point or exponent; REAL and NUMERIC also accept both.
function SQLNumber(const V:TData; const AsInteger:Boolean):TData;
var S:String;
    I,Digits,E:Integer;
    N:Int64;
    D:Double;
    F:TFormatSettings;
begin
  if not VarIsStr(V) then
  begin
    if not AsInteger then Exit(V);
    if VarType(V) in [varInt64,varInteger,varSmallint,varByte] then Exit(V);
    D:=V;
    if D>=9223372036854775808.0 then Exit(High(Int64));
    if D<=-9223372036854775808.0 then Exit(Low(Int64));
    Exit(Trunc(D));
  end;
  S:=TrimLeft(VarToStr(V));
  I:=1;
  if (I<=Length(S)) and CharInSet(S[I],['+','-']) then Inc(I);
  Digits:=I;
  while (I<=Length(S)) and CharInSet(S[I],['0'..'9']) do Inc(I);
  if AsInteger then
  begin
    if I=Digits then Exit(0);
    if TryStrToInt64(Copy(S,1,I-1),N) then Exit(N);
    if S[1]='-' then Exit(Low(Int64)) else Exit(High(Int64));
  end;
  if (I<=Length(S)) and (S[I]='.') then
  begin
    Inc(I);
    while (I<=Length(S)) and CharInSet(S[I],['0'..'9']) do Inc(I);
  end;
  if (I<=Length(S)) and CharInSet(S[I],['e','E']) then
  begin
    E:=I;
    Inc(I);
    if (I<=Length(S)) and CharInSet(S[I],['+','-']) then Inc(I);
    Digits:=I;
    while (I<=Length(S)) and CharInSet(S[I],['0'..'9']) do Inc(I);
    if I=Digits then I:=E;
  end;
  F:=FormatSettings;
  F.DecimalSeparator:='.';
  F.ThousandSeparator:=#0;
  if TryStrToFloat(Copy(S,1,I-1),D,F) then result:=D else result:=0;
end;

function SQLTextValue(const V:TData):String;
var F:TFormatSettings;
begin
  if not VarIsFloat(V) then Exit(VarToStr(V));
  F:=FormatSettings;
  F.DecimalSeparator:='.';
  result:=FloatToStr({$IFDEF FPC}Extended(V){$ELSE}V{$ENDIF},F);
  if (Pos('.',result)=0) and (Pos('E',result)=0) then result:=result+'.0';
end;

class function TSQLCase.FromString(const S:String):TParameterExpression;
begin
  if SameText(S,'SQLCase') then result:=TSQLCase.Create
  else result:=nil;
end;

procedure TSQLCase.SetExpression(const Value:TExpression);
begin
  inherited;
  if (FParams=nil) or (FParams.Count<3) then
     raise ESQLParser.Create('Invalid CASE arguments');
end;

function TSQLCase.ToString:String;
begin
  result:='SQLCase'+SQLArguments(FParams);
end;

// Arguments are [subject,] condition,value pairs and a final fallback.
function TSQLCase.ColumnKind:TDataKind;
var I:Integer;
    K:TDataKind;
    Found:Boolean;
begin
  result:=dkText;
  Found:=False;
  I:=1+Ord(not Odd(FParams.Count));
  repeat
    if not (FParams[I] is TNullExpression) then
    begin
      K:=TDataExpression.KindOf(FParams[I]);
      if not Found then result:=K
      else if K<>result then
        if (K in [dkInt32,dkInt64]) and (result in [dkInt32,dkInt64]) then result:=dkInt64
        else if (K in [dkInt32..dkExtended]) and (result in [dkInt32..dkExtended]) then result:=dkDouble
        else Exit(dkText);
      Found:=True;
    end;
    if I=FParams.Count-1 then Break;
    if I=FParams.Count-2 then Inc(I) else Inc(I,2);
  until False;
end;

function TSQLCase.ResultClass:TExpressionClass;
begin
  case ColumnKind of
    dkInt32,dkInt64: result:=TIntegerExpression;
    dkSingle,dkDouble,dkExtended: result:=TFloatExpression;
  else result:=TTextExpression;
  end;
end;

// Preserve UNKNOWN through NOT, AND and OR until WHEN selects a branch.
function CaseCondition(const E:TExpression):TData;
var L:TLogicalExpression;
    A,B:TData;
    IsAnd:Boolean;
begin
  if E is TUnaryNotExpression then
  begin
    A:=CaseCondition(TUnaryNotExpression(E).Expression);
    if VarIsNull(A) then Exit(Null);
    Exit(not Boolean(A));
  end;
  if E is TLogicalExpression then
  begin
    L:=TLogicalExpression(E);
    if L.Operand in [TLogicalOperand.&And,TLogicalOperand.&Or] then
    begin
      IsAnd:=L.Operand=TLogicalOperand.&And;
      A:=CaseCondition(L.Left);
      if not VarIsNull(A) and (Boolean(A)<>IsAnd) then Exit(A);
      B:=CaseCondition(L.Right);
      if not VarIsNull(B) and (Boolean(B)<>IsAnd) then Exit(B);
      if VarIsNull(A) or VarIsNull(B) then Exit(Null);
      Exit(IsAnd);
    end;
    A:=L.Left.Value;
    B:=L.Right.Value;
    if VarIsNull(A) or VarIsNull(B) then Exit(Null);
    case L.Operand of
      TLogicalOperand.Equal: Exit(A=B);
      TLogicalOperand.NotEqual: Exit(A<>B);
      TLogicalOperand.Greater: Exit(A>B);
      TLogicalOperand.Lower: Exit(A<B);
      TLogicalOperand.GreaterOrEqual: Exit(A>=B);
      TLogicalOperand.LowerOrEqual: Exit(A<=B);
    end;
  end;
  A:=E.Value;
  if VarIsNull(A) then Exit(Null);
  if VarIsStr(A) then A:=SQLNumber(A,False);
  result:=A<>0;
end;

function TSQLCase.Value:TData;
var Subject,V:TData;
    I:Integer;
    Simple:Boolean;
begin
  Simple:=not Odd(FParams.Count);
  if Simple then Subject:=FParams[0].Value;
  I:=Ord(Simple);
  while I<FParams.Count-1 do
  begin
    if Simple then
    begin
      V:=FParams[I].Value;
      if not VarIsNull(Subject) and not VarIsNull(V) and (Subject=V) then
         Exit(FParams[I+1].Value);
    end
    else
    begin
      V:=CaseCondition(FParams[I]);
      if not VarIsNull(V) and Boolean(V) then Exit(FParams[I+1].Value);
    end;
    Inc(I,2);
  end;
  result:=FParams[I].Value;
end;

function TSQLScalar.Value:TData;
var A,B,C:TData;
    S,T:String;
    P:Integer;
    Size:Int64;
begin
  if FParams=nil then A:=Expression.Value else A:=FParams[0].Value;
  if VarIsNull(A) then Exit(Null);
  case Op of
    soInteger,soNumeric: Exit(SQLNumber(A,Op=soInteger));
    soReal: Exit(Double(SQLNumber(A,False)));
    soText: Exit(SQLTextValue(A));
  end;
  B:=FParams[1].Value;
  if VarIsNull(B) then Exit(Null);
  if FParams.Count=3 then
  begin
    C:=FParams[2].Value;
    if VarIsNull(C) then Exit(Null);
  end;
  S:=SQLTextValue(A);
  if Op=soSubstr then
  begin
    if FParams.Count=3 then Size:=SQLNumber(C,True) else Size:=High(Integer);
    Exit(SQLSubstring(S,SQLNumber(B,True),Size));
  end;
  T:=SQLTextValue(B);
  case Op of
    soConcat: result:=S+T;
    soReplace: if T='' then result:=S
               else result:=StringReplace(S,T,SQLTextValue(C),[rfReplaceAll]);
    soInstr:
      begin
        if T='' then Exit(1);
        P:=Pos(T,S);
        if P=0 then result:=0 else result:=1+CodePointCount(S,P);
      end;
  end;
end;

function MatchesLike(const Text,Pattern:String; const Escape:Integer):Boolean;

  function Fold(const C:Integer):Integer;
  begin
    // SQLite's default LIKE folds only ASCII letters.
    if (C>=Ord('A')) and (C<=Ord('Z')) then result:=C+32
    else result:=C;
  end;

var P,T,RetryPattern,RetryText,C,Ch : Integer;
    Literal : Boolean;
begin
  P:=1;
  T:=1;
  RetryPattern:=0;
  RetryText:=0;
  repeat
    C:=NextCodePoint(Pattern,P);
    Literal:=(C>=0) and (C=Escape);
    if Literal then
    begin
      C:=NextCodePoint(Pattern,P);
      if C<0 then Exit(False);
    end
    else if C=Ord('%') then
    begin
      // Try zero characters first, then extend the most recent wildcard.
      RetryPattern:=P;
      RetryText:=T;
      Continue;
    end;

    Ch:=NextCodePoint(Text,T);
    if Ch<0 then Exit(C<0);
    if (not Literal and (C=Ord('_'))) or (Fold(C)=Fold(Ch)) then Continue;
    if (RetryPattern=0) or (RetryText>Length(Text)) then Exit(False);
    NextCodePoint(Text,RetryText);
    T:=RetryText;
    P:=RetryPattern;
  until False;
end;

function TSQLLike.Value:TData;
var Col : TDataItemExpression;
    Row : TInteger;
begin
  // Read text directly for a literal pattern without ESCAPE.
  if (FParams<>nil) and (FParams.Count=3) and
     (FParams[0] is TDataItemExpression) and
     (FParams[1] is TTextExpression) and
     (FParams[2] is TIntegerExpression) then
  begin
    Col:=TDataItemExpression(FParams[0]);
    if (Col.Data<>nil) and (Col.Data.Kind=dkText) and (Col.Hops<>nil) then
    begin
      Row:=Col.Hops.Index;
      if (Row=-1) or Col.Data.Missing[Row] then Exit(TExpression.Null);
      Exit(Ord(MatchesLike(Col.Data.TextData[Row],TTextExpression(FParams[1]).Text,-1)
               xor (TIntegerExpression(FParams[2]).Number<>0)));
    end;
  end;

  result:=GeneralValue;
end;

function TSQLLike.GeneralValue:TData;
var Subject,Pattern,Marker : TData;
    Escape,P : Integer;
    S : String;
    Negated : Boolean;
begin
  if (FParams=nil) or not (FParams.Count in [3,4]) then
     raise ESQLParser.Create('Invalid LIKE arguments');
  Subject:=FParams[0].Value;
  Pattern:=FParams[1].Value;
  if VarIsNull(Subject) or VarIsNull(Pattern) then Exit(TExpression.Null);
  Negated:=FParams[2].Value<>0;
  Escape:=-1;
  if FParams.Count=4 then
  begin
    Marker:=FParams[3].Value;
    if VarIsNull(Marker) then Exit(TExpression.Null);
    S:=VarToStr(Marker);
    P:=1;
    Escape:=NextCodePoint(S,P);
    if (Escape<0) or (P<=Length(S)) then
       raise ESQLParser.Create('ESCAPE requires a single character');
  end;
  result:=Ord(MatchesLike(VarToStr(Subject),VarToStr(Pattern),Escape) xor Negated);
end;

class function TSQLInList.FromString(const S:String):TParameterExpression;
begin
  if SameText(S,'SQLInList') then result:=TSQLInList.Create
  else result:=nil;
end;

function TSQLInList.ToString:String;
begin
  result:='SQLInList'+SQLArguments(FParams);
end;

function TSQLInList.Value:TData;
var Subject,Item : TData;
    I : Integer;
    Negated,HasNull : Boolean;
begin
  if (FParams=nil) or (FParams.Count<3) then
     raise ESQLParser.Create('Invalid IN arguments');
  Subject:=FParams[0].Value;
  Negated:=FParams[1].Value<>0;
  HasNull:=FParams[2].Value<>0;
  // An empty list has no matches, even for a missing subject.
  if (FParams.Count=3) and not HasNull then Exit(Ord(Negated));
  if VarIsNull(Subject) then Exit(TExpression.Null);
  for I:=3 to FParams.Count-1 do
  begin
    Item:=FParams[I].Value;
    if VarIsNull(Item) then HasNull:=True
    else if Subject=Item then Exit(Ord(not Negated));
  end;
  if HasNull then Exit(TExpression.Null);
  result:=Ord(Negated);
end;

function TSQLBetween.ToString:String;
begin
  result:='SQLBetween'+SQLArguments(FParams);
end;

function TSQLBetween.Value:TData;
var Col:TDataItemExpression;
    Row:TInteger;
    Num:Int64;
    Bounds:TIntegerBounds;
begin
  Col:=IntegerColumn(Bounds);
  if (Col<>nil) and (Col.Hops<>nil) then
  begin
    Row:=Col.Hops.Index;
    if (Row=-1) or Col.Data.Missing[Row] then Exit(TExpression.Null);
    if Col.Data.Kind=dkInt64 then Num:=Col.Data.Int64Data[Row]
    else Num:=Col.Data.Int32Data[Row];
    Exit(Ord(Bounds.Matches(Num)));
  end;
  result:=GeneralValue;
end;

function TSQLBetween.GeneralValue:TData;
var V,L,H : TData;
    Negated,Inside : Boolean;
begin
  if (FParams=nil) or (FParams.Count<>4) then
     raise ESQLParser.Create('Invalid BETWEEN arguments');
  V:=FParams[0].Value;
  L:=FParams[1].Value;
  H:=FParams[2].Value;
  Negated:=FParams[3].Value<>0;
  if VarIsNull(V) then Exit(TExpression.Null);
  if (not VarIsNull(L) and (V<L)) or (not VarIsNull(H) and (V>H)) then
     Inside:=False
  else if VarIsNull(L) or VarIsNull(H) then Exit(TExpression.Null)
  else Inside:=True;
  result:=Ord(Inside xor Negated);
end;

Destructor TSQLDataItemOwner.Destroy;
begin
  Data.Free;
  inherited;
end;

function IsQuoted(const S:String):Boolean;
begin
  result:=(Copy(S,1,1)='"') and (Copy(S,Length(S),1)='"');
end;

function EscapedName(const AName:String):String; overload;
begin
  if {(not IsQuoted(AName)) and} (Pos(' ',AName)>0) then
     result:='{'+AName+'}'
  else
     result:=AName;
end;

function EscapedName(const AData:TDataItem):String; overload;
begin
  result:=AData.Name;

  if not (AData is TExpressionColumn) then
     result:=EscapedName(result);
end;

function ParentAndName(const AItem:TDataItem):String;
begin
  if AItem=nil then
     result:='?' // raise ?
  else
  if (AItem.Parent=nil) or (AItem.Parent.Name='') then
     result:=EscapedName(AItem)
  else
     result:=EscapedName(AItem.Parent)+'.'+EscapedName(AItem);
end;

class function TBISQL.Where(const AMain:TDataItem; const AData:TDataArray):String;

  function FindDetail(const AItem:TDataItem):TDataItem;
  var tmp : TDataItem;
  begin
    // Pending: Use TDataHops to find the master-detail link between AMain and AItem

    if AMain<>nil then
    for tmp in AMain.Items.AsArray do
        if (tmp.Master<>nil) and (tmp.Master.Parent=AItem) then
           Exit(tmp);

    result:=nil;
  end;

  function LinkToData(const AItem:TDataItem):String;
  var tmp : TDataItem;
  begin
    tmp:=FindDetail(AItem);

    if tmp=nil then
       result:='' // raise !
    else
       result:=ParentAndName(tmp.Master)+'='+ParentAndName(tmp);
  end;

var t : Integer;
    tmpLink : String;
begin
  result:='';

  for t:=0 to AData.Count-1 do
  begin
    tmpLink:=LinkToData(AData[t]);

    if tmpLink<>'' then
    begin
      if result<>'' then
         result:=result+' and ';

      if AData.Count=1 then
         result:=result+tmpLink
      else
         result:=result+'('+tmpLink+')';
    end;
  end;
end;

class function TBISQL.FromItems(const AMain:TDataItem; const AData:TDataArray):TDataArray;

  function IsValidFrom(const AData:TDataItem):Boolean;
  begin
    result:=(AData<>nil) and (AData<>AMain) and (not AData.IsChildOf(AMain));
  end;

var t : Integer;
    tmp : TDataItem;
begin
  result:=nil;

  result.Add(AMain);

  for t:=0 to AData.Count-1 do
  begin
    tmp:=AData[t];

    if tmp.Kind<>TDataKind.dkUnknown then
       tmp:=tmp.Parent;

    if IsValidFrom(tmp) then
       if not result.Exists(tmp) then
          result.Add(tmp);
  end;
end;

class function TBISQL.From(const AMain:TDataItem; const AData:TDataArray):String;
var t,
    tmpCount : Integer;
begin
  tmpCount:=AData.Count;

  if tmpCount=0 then
     result:=' from ?'
  else
  begin
    result:=' from ';

    for t:=0 to tmpCount-1 do
    begin
      if t>0 then
         result:=result+', ';

      result:=result+From(AData[t]);
    end;
  end;
end;

function NameOfItem(const AMain,AItem:TDataItem; var AData:TDataArray):String;
begin
  if (AItem.Parent<>nil) and (AItem.Parent=AMain) then
     result:=EscapedName(AItem)
  else
  if AItem.Parent=nil then
     result:=EscapedName(AItem)
  else
  begin
    if not AData.Exists(AItem.Parent) then
       AData.Add(AItem.Parent);

    result:=ParentAndName(AItem);
  end;
end;

class function TBISQL.FilterOf(const AFilter:TExpression):String;
begin
  if AFilter=nil then
     result:=''
  else
     result:=AFilter.ToString;
end;

{ TBISQL }

function AsName(const AName:String):String;
begin
  if AName='' then
     result:=''
  else
     result:=' as '+EscapedName(AName);
end;

class function TBISQL.FromWhereFilter(const AMain:TDataItem;
                                      const AFilter:TExpression;
                                      const AData:TDataArray): String;
var tmpFilter,
    tmpWhere : String;
begin
  result:=From(AMain,AData);

  tmpWhere:=Where(AMain,AData);

  if tmpWhere<>'' then
     result:=result+' where '+tmpWhere;

  tmpFilter:=FilterOf(AFilter);

  if tmpFilter<>'' then
     if tmpWhere='' then
        result:=result+' where '+tmpFilter
     else
        result:=result+' and ('+tmpFilter+')';
end;

function SQLOrderBy(const ASort:TSortItems; const AMain:TDataItem;
                    var tmpData:TDataArray; const ASelect:TDataSelect):String;
var t,
    tmpCount : Integer;
    tmp : String;
    Item : TDataCursorItem;
begin
  result:='';

  tmpCount:=0;

  for t:=0 to High(ASort.Items) do
  if ASort.Items[t].Active then
  begin
    if tmpCount=0 then
       result:='order by '
    else
       result:=result+', ';

    if ASort.Items[t].Data is TExpressionColumn then
       tmp:=TExpressionColumn(ASort.Items[t].Data).Expression.ToString
    else
       tmp:=NameOfItem(AMain,ASort.Items[t].Data,tmpData);

    if ASelect<>nil then
      for Item in ASelect.Items do
          if Item.Active and (Item.Data=ASort.Items[t].Data) and (Item.Name<>'') then
          begin
            tmp:=EscapedName(Item.Name);
            Break;
          end;

    result:=result+tmp;

    if ASort.Items[t].Descending then
       result:=result+' desc';

    Inc(tmpCount);
  end;
end;

class function TBISQL.From(const ASelect: TDataSelect): String;
var
  tmpData : TDataArray;

  function ActiveSelectName(const AIndex:Integer):String;
  var tmp : Integer;
      tmpItem : TDataCursorItem;
  begin
    tmp:=0;

    for tmpItem in ASelect.Items do
        if tmpItem.Active then
        begin
          if tmp=AIndex then
             Exit(tmpItem.Name);

          Inc(tmp);
        end;

    result:='';
  end;

  function SelectedItems:String;

    function ItemToString(const AIndex:Integer; const AItem:TDataItem):String;
    begin
      if ASelect.Data=AItem then
         result:=EscapedName(AItem)+'.*'
      else
         result:=NameOfItem(ASelect.Data,AItem,tmpData)+AsName(ActiveSelectName(AIndex));
    end;

  var t,
      L : Integer;
  begin
    L:=Length(tmpData);

    if (L=1) and tmpData[0].AsTable then
       result:=' *'
    else
    begin
      result:='';

      for t:=0 to L-1 do
      begin
        result:=result+' '+ItemToString(t,tmpData[t]);

        if t<L-1 then
           result:=result+',';
      end;
    end;
  end;

var tmp : TDataItem;
    tmpFrom : TDataArray;
begin
  if (ASelect=nil) or (Length(ASelect.DataItems)=0) then
     result:=''
  else
  begin
    result:='select';

    if ASelect.Distinct then
       result:=result+' distinct';

    tmp:=ASelect.MainData;

    tmpData:=ASelect.DataItems;

    result:=result+SelectedItems;

    tmpFrom:=FromItems(tmp,tmpData);

    result:=result+FromWhereFilter(tmp,ASelect.Filter,tmpFrom);

    if ASelect.SortBy.Items<>nil then
       result:=result+' '+SQLOrderBy(ASelect.SortBy,ASelect.Data,tmpData,ASelect);

    if ASelect.Max>0 then
       result:=result+' limit '+IntToStr(ASelect.Max);

    if ASelect.Start>0 then
       result:=result+' offset '+IntToStr(ASelect.Start);
  end;
end;

class function TBISQL.From(const ASummary: TSummary): String;
var
  tmpData : TDataArray;

  function MeasureOf(const AMeasure:TMeasure):String;
  var tmp : TDataItem;
      NumberFormat : TFormatSettings;
  begin
    result:=AMeasure.Aggregate.ToString+'(';

    if AMeasure.Missing.AsZero then
       result:=result+'BI_ZERO(';

    tmp:=AMeasure.RealData;

    if tmp=nil then
    begin
      if AMeasure.Expression<>nil then
         result:=result+AMeasure.Expression.ToString
    end
    else
    if tmp.AsTable then
       result:=result+'*'
    else
       result:=result+NameOfItem(ASummary.MainData,tmp,tmpData);

    if AMeasure.Missing.AsZero then
       result:=result+')';

    if (AMeasure.Aggregate=TAggregate.Percentile) and (AMeasure.Percentile<>90) then
    begin
      NumberFormat:=FormatSettings;
      NumberFormat.DecimalSeparator:='.';
      result:=result+', '+FloatToStr(AMeasure.Percentile,NumberFormat);
    end;

    if (AMeasure.Aggregate=TAggregate.GroupConcat) and (AMeasure.Separator<>',') then
       result:=result+', '+QuotedStr(AMeasure.Separator);

    result:=result+')';
  end;

  function GroupField(const Group:TGroupBy):String;
  var Field:TDataItem;
  begin
    Field:=Group.RealData;
    if (Field=nil) or (Field is TExpressionColumn) then
       result:='('+TDataItemExpression.TextFor(Group.Expression,ASummary.MainData)+')'
    else
       result:=NameOfItem(ASummary.MainData,Field,tmpData);
  end;

  function GroupBy(const By:TGroupBys; const AddAsName:Boolean):String;
  var t : Integer;
      tmp : String;
      tmpReal : TDataItem;
      Automatic : Boolean;
  begin
    result:='';
    // Legacy wrappers preserve unspecified native dimensions in mixed layouts.
    Automatic:=False;
    for t:=0 to By.Count-1 do
      if By[t].Layout=TGroupByLayout.Automatic then Automatic:=True;

    for t:=0 to By.Count-1 do
    begin
      if t>0 then
         result:=result+',';

      tmpReal:=By[t].RealData;

      tmp:=GroupField(By[t]);

      if not AddAsName then
      begin
        if By[t].Histogram.Active then
           tmp:='BI_HISTOGRAM('+tmp+')'
        else if not By[t].IncludeNulls and (tmpReal<>nil) and (tmpReal.Missing.Count>0) then
           tmp:='BI_NON_NULL('+tmp+')';
        if Automatic then
          case By[t].Layout of
            TGroupByLayout.Rows: tmp:='BI_ROWS('+tmp+')';
            TGroupByLayout.Items: tmp:='BI_ITEMS('+tmp+')';
          end;
      end;

      if By[t].DatePart=TDateTimePart.None then
         result:=result+' '+tmp
      else
         result:=result+' '+By[t].DatePart.ToCode+'('+tmp+')';

      if not AddAsName then
      begin
        if not Automatic then case By[t].Layout of
          TGroupByLayout.Rows: result:=result+' ROWS';
          TGroupByLayout.Items: result:=result+' COLUMNS';
        end;
      end
      else if (By[t].Name='') and (tmpReal is TExpressionColumn) and
            (tmp<>'('+By[t].Expression.ToString+')') then
            result:=result+' as {'+By[t].Expression.ToString+'}'
         else
            result:=result+AsName(By[t].Name);
    end;
  end;

  // Expand bound names only, never substrings inside identifiers or literals.
  function Expand(const Formula:String; const Previous:TTextArray):String;
  var I,J,K:Integer;
      Token,Name:String;
      Quote:Char;
      M:TMeasure;
  begin
    result:='';
    I:=1;
    while I<=Length(Formula) do
    begin
      J:=I;
      case Formula[I] of
        '''','"','{':
          begin
            Quote:=Formula[I];
            if Quote='{' then Quote:='}';
            Inc(I);
            while (I<=Length(Formula)) and (Formula[I]<>Quote) do Inc(I);
            Inc(I);
            if Quote<>'}' then
            begin
              result:=result+Copy(Formula,J,I-J);
              Continue;
            end;
            Name:=Copy(Formula,J+1,I-J-2);
          end;
        'a'..'z','A'..'Z','_':
          begin
            repeat Inc(I) until (I>Length(Formula)) or
              not CharInSet(Formula[I],['a'..'z','A'..'Z','0'..'9','_']);
            Name:=Copy(Formula,J,I-J);
          end;
      else
        result:=result+Formula[I];
        Inc(I);
        Continue;
      end;
      Token:=Copy(Formula,J,I-J);
      if (I>Length(Formula)) or (Formula[I]<>'(') then
      begin
        for K:=0 to ASummary.By.Count-1 do
            if (ASummary.By[K].Name<>'') and SameText(Name,ASummary.By[K].Name) then
            begin
              Token:=GroupField(ASummary.By[K]);
              Break;
            end;
        for M in ASummary.Measures do
            if SameText(Name,M.Name) or ((M.Name='') and SameText(Name,M.ToString)) then
            begin
              Token:=MeasureOf(M);
              Break;
            end;
        for K:=0 to High(Previous) do
            if SameText(Name,ASummary.Calculated.Names[K]) then
            begin
              Token:='('+Previous[K]+')';
              Break;
            end;
      end;
      result:=result+Token;
    end;
  end;

var t : Integer;
    Expanded:TTextArray;
    Condition:String;
    Calc:TCalculatedMeasures;
begin
  if (ASummary=nil) or ((ASummary.Measures.Count=0) and (ASummary.By.Count=0)) then
     result:=''
  else
  begin
    ASummary.Prepare;

    tmpData.Add(ASummary.MainData);

    result:='select';

    Calc:=ASummary.Calculated;
    if not Calc.ProjectOnly then
    begin
      if ASummary.By.Count>0 then
         result:=result+GroupBy(ASummary.By,True);
      for t:=0 to ASummary.Measures.Count-1 do
      begin
        if (t>0) or (ASummary.By.Count>0) then result:=result+',';
        result:=result+' '+MeasureOf(ASummary.Measures[t])+AsName(ASummary.Measures[t].Name);
      end;
    end;

    for t:=0 to Calc.Count-1 do
    begin
      if (t>0) or not Calc.ProjectOnly then result:=result+',';
      if Calc.ProjectOnly then
         result:=result+' '+Expand(Calc.Expressions[t],nil)
      else
      begin
        Expanded.Append(Expand(Calc.Expressions[t],Expanded));
        result:=result+' '+Expanded[t];
      end;
      result:=result+AsName(Calc.Names[t]);
    end;

    result:=result+FromWhereFilter(ASummary.MainData,ASummary.Filter,tmpData);

    // Add pending hops:
    {
    for t:=0 to High(ASummary.Hops.Data) do
        if not tmpData.Exists(ASummary.Hops.Data[t]) then
           tmpData.Add(ASummary.Hops.Data[t]);
    }


    if ASummary.By.Count>0 then
       result:=result+' group by'+GroupBy(ASummary.By,False);

    Condition:=ASummary.Having.ToString;
    if Calc.ProjectOnly then Condition:=Expand(Condition,nil);
    if Condition<>'' then result:=result+' having '+Condition;

    for t:=0 to High(Calc.OrderBy) do
    begin
      if t=0 then result:=result+' order by ' else result:=result+', ';
      result:=result+Expand(Calc.OrderBy[t],nil);
    end;

    if ASummary.SortBy.ActiveCount>0 then
       result:=result+' '+SQLOrderBy(ASummary.SortBy,ASummary.MainData,tmpData,nil);

    if ASummary.Limit>=0 then result:=result+' limit '+IntToStr(ASummary.Limit);
    if ASummary.Start>0 then result:=result+' offset '+IntToStr(ASummary.Start);
  end;
end;

class function TBISQL.ProviderFrom(const AData:TDataItem; const SQL: String;
                           const GetData:TGetDataProc=nil;
                           const ErrorProc:TBIErrorProc=nil): TDataProvider;
var tmp : TSQLParser;
begin
  tmp:=TSQLParser.Create(AData,SQL);
  tmp.OnGetData:=GetData;
  try
    result:=tmp.Parse(ErrorProc);
  finally
    tmp.Free;
  end;
end;

class function TBISQL.From(const AData:TDataItem; const SQL: String;
                           const GetData:TGetDataProc=nil;
                           const ErrorProc:TBIErrorProc=nil): TDataItem;
begin
  result:=TSQLParser.DataFrom(ProviderFrom(AData,SQL,GetData,ErrorProc));
end;

class function TBISQL.From(const AData: TDataItem): String;
begin
  if AData.Provider=nil then
     result:=''
  else
  begin
    result:=From(AData.Provider);

    if result<>'' then
       result:='( '+result+' )';
  end;

  if result='' then
     result:=EscapedName(AData);
end;

type
  TBIQueryAccess=class(TBIQuery);

class function TBISQL.From(const AProvider: TDataProvider): String;
var tmp : TDataProvider;
begin
  if AProvider is TBIQuery then
     tmp:=TBIQueryAccess(AProvider).CreateProvider
  else
     tmp:=AProvider;

  try
    if tmp is TDataSelect then
       result:=From(tmp as TDataSelect)
    else
    if tmp is TSummary then
       result:=From(tmp as TSummary)
    else
       result:='';
  finally
    if tmp<>AProvider then
       tmp.Free;
  end;
end;

{ TSQLParser }

Constructor TSQLParser.Create(const AData:TDataItem; const AText: String);
begin
  inherited Create;

  FData:=AData;
  FText:=AText;

  ILength:=Length(FText);

  if ILength>0 then
     IPos:=1;
end;

procedure TSQLParser.DoError(const AError: String);
var tmp : String;
begin
  tmp:='SQL Parse Error: '+AError+' at position: '+IntToStr(IPos);

  if (not Assigned(FError)) or (not FError(Self,tmp)) then
     raise ESQLParser.Create(tmp);
end;

function TSQLParser.CallDoError(const Sender:TObject; const Error:String):Boolean;
begin
  DoError(Error);
  result:=True;
end;

function TSQLParser.EndOfText:Boolean;
begin
  result:=(IPos>ILength) or (ILength=0);
end;

function IsClause(const AText:String):Boolean;
begin
  result:=SameText(AText,'select') or
          SameText(AText,'from') or
          SameText(AText,'group') or
          SameText(AText,'order') or
          SameText(AText,'sort') or  // <-- alias to "order"
          SameText(AText,'where') or
          SameText(AText,'having') or
          SameText(AText,'limit') or
          SameText(AText,'offset');
end;

function TSQLParser.GetExpressions:TTextArray;
var tmp : String;
    L,Old : Integer;
    tmpExp : String;
    AfterComma : Boolean;
begin
  result:=nil;

  tmpExp:='';
  AfterComma:=False;

  while not EndOfText do
  begin
    Old:=IPos;

    tmp:=Trim(NextIdent);

    if (tmp='') or IsClause(tmp) then
    begin
      IPos:=Old;

      // Pending: Parse recurvise "select"

      break;
    end
    else
    begin
      L:=Length(tmp);

      if tmp[L]=',' then
      begin
        tmp:=Trim(tmpExp+' '+Copy(tmp,1,L-1));

        if tmp='' then
           DoError('Missing expression before comma')
        else
           result.Append(tmp);

        tmpExp:='';
        AfterComma:=True;
      end
      else
      begin
        tmpExp:=tmpExp+' '+tmp;
        AfterComma:=False;
      end;
    end;
  end;

  tmpExp:=Trim(tmpExp);

  if tmpExp<>'' then
     result.Append(tmpExp)
  else
  if AfterComma then
     DoError('Missing expression after comma');
end;

function TSQLParser.GetExpression: String;
var tmp : String;
    Old : Integer;
begin
  result:='';

  while not EndOfText do
  begin
    Old:=IPos;

    tmp:=Trim(NextIdent);

    if (tmp='') or IsClause(tmp) then
    begin
      IPos:=Old;
      break;
    end
    else
      result:=result+' '+tmp;
  end;

  result:=Trim(result);
end;

procedure TSQLParser.SkipDelimiters;
begin
  while not EndOfText do
  begin
    case FText[IPos] of
      ' ',
      #13,#9,
      #10 : Inc(IPos);
    else
      break;
    end;
  end;
end;

function TSQLParser.NextIdent:String;
var Ch : Char;
    InBreak : Boolean;
    Quote : Char;
    Parens : Integer;
begin
  Quote:=#0;
  InBreak:=False;

  result:='';

  Parens:=0;

  while not EndOfText do
  begin
    Ch:=FText[IPos];

    case Ch of
      '(' : begin
              // SQL rounds half away from zero. Keep Delphi rounding outside SQL.
              if (Quote=#0) and not InBreak and (Length(result)>=5) and
                 SameText(Copy(result,Length(result)-4,5),'ROUND') and
                 ((Length(result)=5) or not CharInSet(result[Length(result)-5],
                    ['a'..'z','A'..'Z','0'..'9','_'])) then
                 Insert('SQL',result,Length(result)-4);
              result:=result+Ch;

              if (Quote=#0) and (not InBreak) then
                 Inc(Parens);
            end;
      ')' : begin
              result:=result+Ch;

              if (Quote=#0) and (not InBreak) then
              begin
                if Parens=0 then
                   DoError('Unexpected closing parenthesis');

                Dec(Parens);
              end;
            end;

      ',' : if (Quote=#0) and (not InBreak) and (Parens=0) then
            begin
              result:=result+Ch;
              Inc(IPos);
              break;
            end
            else
              result:=result+Ch;

      ' ',
      #13,#9,
      #10 : if (Quote<>#0) or InBreak or (Parens>0) then
               result:=result+Ch
            else
               break;

      '"','''' : begin
              result:=result+Ch;

              if not InBreak then
              begin
                if Quote=#0 then
                   Quote:=Ch
                else
                if Quote=Ch then
                begin
                  // A doubled quote is an escaped quote, not the end.
                  if (IPos<ILength) and (FText[IPos+1]=Ch) then
                  begin
                    Inc(IPos);
                    result:=result+Ch;
                  end
                  else
                    Quote:=#0;
                end;
              end;
            end;

      '{' : begin
              result:=result+Ch;

              if (Quote=#0) and (not InBreak) then
                 InBreak:=True;
            end;

      '}' : begin
              result:=result+Ch;

              if (Quote=#0) and InBreak then
                 InBreak:=False;
            end;
    else
      result:=result+Ch;
    end;

    Inc(IPos);
  end;

  if Quote<>#0 then
     DoError('Unterminated quoted text');

  if InBreak then
     DoError('Unterminated escaped name');

  if Parens<>0 then
     DoError('Unbalanced parentheses');

  SkipDelimiters;
end;

function TSQLParser.Optional(const AText: String): Boolean;
var Old : Integer;
begin
  Old:=IPos;
  result:=SameText(NextIdent,AText);

  if not result then
     IPos:=Old;
end;

function FunctionClose(const S:String; const Opening:Integer):Integer;
var I,Depth : Integer;
    Quote : Char;
begin
  Depth:=0;
  Quote:=#0;
  for I:=Opening to Length(S) do
      if Quote<>#0 then
      begin
        if S[I]=Quote then
           Quote:=#0;
      end
      else
      case S[I] of
        '"','''': Quote:=S[I];
        '{': Quote:='}';
        '(': Inc(Depth);
        ')': begin
               Dec(Depth);
               if Depth=0 then
                  Exit(I);
             end;
      end;
  result:=0;
end;

class function TSQLParser.GetFunction(var S:String; out AFunc:String):Boolean;
var Opening,Closing : Integer;
begin
  Opening:=Pos('(',S);
  if Opening=0 then
     Exit(False);

  AFunc:=Trim(Copy(S,1,Opening-1));
  Closing:=FunctionClose(S,Opening);
  result:=(AFunc<>'') and (Closing>Opening);
  if result then
     S:=Copy(S,Opening+1,Closing-Opening-1);
end;

function ReplaceDots(const S:String):String;
begin
  result:=StringReplace(S,'.','|',[rfReplaceAll]);
end;

{$IFDEF FPC}
function TSQLParser.SkipError(const APos:Integer; const AMessage:String):Boolean;
{$ELSE}
class function TSQLParser.SkipError(const APos:Integer; const AMessage:String):Boolean;
{$ENDIF}
begin
  result:=True;
end;

class function TSQLParser.IgnoreError(const Sender:TObject; const Error:String):Boolean;
begin
  result:=True; // <-- do not raise error
end;

class function TSQLParser.DataFromString(const AData:TDataItem; const S:String):TDataItem;
begin
  result:=TSQLParser.StringToData(AData,S,IgnoreError);
end;

class function TSQLParser.StringToData(const AData:TDataItem; const S:String; const ErrorProc:TBIErrorProc):TDataItem;
var tmp : String;
begin
  if SameText(AData.Name,S) then
     result:=AData
  else
  if Pos('|',S)>0 then
     result:=TStore.OriginToData(AData,TStore.DefaultName,S,ErrorProc)
  else
  begin
    result:=AData.Items.Find(S);

    if result=nil then
    begin
      tmp:=TStore.OriginOf(AData,TStore.DefaultName);
      result:=TStore.OriginToData(nil,TStore.DefaultName,tmp+'|'+ReplaceDots(S),ErrorProc);
    end;
  end;
end;

function SplitIdents(const S:String):TArrayOfStrings{TStringArray};
var tmp : TSQLParser;
    tmpS : String;
begin
  result:=nil;

  tmp:=TSQLParser.Create(nil,S);
  try
    while not tmp.EndOfText do
    begin
      tmpS:=tmp.NextIdent;

      if tmpS<>'' then
         result.Add(tmpS);
    end;
  finally
    tmp.Free;
  end;
end;

function ParseSortDirection(const S:String; out IsAscending:Boolean):Boolean;
begin
  result:=True;

  if S='' then
     IsAscending:=True
  else
  if SameText(S,'ascending') or SameText(S,'asc') then
     IsAscending:=True
  else
  if SameText(S,'descending') or SameText(S,'desc') then
     IsAscending:=False
  else
     result:=False;
end;

function ValidSQLSortParts(const Parts:TStringArray):Boolean;
var Ascending : Boolean;
begin
  case Length(Parts) of
    1: result:=True;
    2: result:=ParseSortDirection(Parts[1],Ascending);
    3: result:=SameText(Parts[2],'case') and ParseSortDirection(Parts[1],Ascending);
  else
    result:=False;
  end;
end;

function GroupSQLExpression(const S:String; const Predicate:Boolean=False):String; forward;

class procedure TSQLParser.ParseSort(const AData:TDataItem; var ASort: TSortItems; const AOrder: TTextArray;
                                     const SQL:Boolean;
                                     const Error:TBIErrorProc;
                                     const SelectItems:TDataCursorItems;
                                     const AllowExpressions:Boolean);

  function GetSortParts(const S:String):TStringArray;
  var Count, I : Integer;
      Ascending : Boolean;
      Operand : TArithmeticOperand;
      Expression : String;
  begin
    if not SQL then
       Exit(TArrayOfStrings{TStringArray}.Split(S,':'));

    result:=SplitIdents(S);
    if AllowExpressions and (Length(result)>1) and
       TArithmeticOperand.FromString(result[1],Operand) then
    begin
      Count:=Length(result);
      if SameText(result[Count-1],'case') then
         Dec(Count);
      if ParseSortDirection(result[Count-1],Ascending) then
         Dec(Count);

      Expression:=result[0];
      for I:=1 to Count-1 do
          Expression:=Expression+' '+result[I];

      for I:=Count to High(result) do
          result[I-Count+1]:=result[I];

      SetLength(result,Length(result)-Count+1);
      result[0]:=Expression;
    end;
  end;

  function GuessIgnoreCase(const ASort:TStringArray):Boolean;
  begin
    // Custom syntax "case"
    if Length(ASort)>2 then
    begin
      if SameText(ASort[2],'case') then
         result:=True
      else
         result:=False
    end
    else
      result:=False;
  end;

  procedure WrongSort(const S:String);
  begin
    if Assigned(Error) then
       Error(nil,Format(BIMsg_Summary_ErrorSortParameter,[S]))
    else
       raise EBIException.CreateFmt(BIMsg_Summary_ErrorSortParameter,[S]);
  end;

  function FindAlias(const Name:String):TDataItem;
  var Item : TDataCursorItem;
      AliasName : String;
  begin
    AliasName:=Name;
    if (Length(Name)>1) and (Name[1]='{') and (Name[Length(Name)]='}') then
       AliasName:=Copy(Name,2,Length(Name)-2);

    for Item in SelectItems do
        if Item.Active and (Item.Name<>'') and SameText(Item.Name,AliasName) then
           Exit(Item.Data);

    result:=nil;
  end;

var tmp : String;
    tmpData : TDataItem;
    tmpSort : TStringArray;
    tmpAscending : Boolean;
    tmpExp : TExpression;
    OwnedData : IInterface;
    Parser : TSQLParser;
begin
  ASort.Clear;

  if AOrder<>nil then
    for tmp in AOrder do
    begin
      tmpSort:=GetSortParts(tmp);

      if SQL and (not ValidSQLSortParts(tmpSort)) then
      begin
        WrongSort(tmp);
        Continue;
      end;

      if Length(tmpSort)>0 then
      begin
        OwnedData:=nil;
        tmpData:=FindAlias(tmpSort[0]);

        if tmpData=nil then
        begin
          // Sort before projection if the key is not a result column.
          if AllowExpressions and (SelectItems<>nil) and (AData<>nil) and
             (SelectItems.Find(AData.Items.Find(tmpSort[0]))<0) and
             ((Pos('|',tmpSort[0])=0) or (Pos('||',tmpSort[0])>0)) then
          begin
            Parser:=TSQLParser.Create(AData,'');
            try
              tmpExp:=Parser.ParseWithAliases(AData,GroupSQLExpression(tmpSort[0]),SelectItems);
            finally
              Parser.Free;
            end;
          end
          else
             tmpData:=DataOf(AData,tmpSort[0],tmpExp);
          if AllowExpressions and (tmpData=nil) and (tmpExp<>nil) then
          begin
            tmpData:=TExpressionColumn.Create(tmpExp);
            OwnedData:=tmpData;
            tmpData.Name:=tmpSort[0];
          end
          else
             tmpExp.Free;
        end;

        if tmpData=nil then
           WrongSort(tmp)
        else
        begin
          tmpAscending:=True;
          if (Length(tmpSort)>1) and (not ParseSortDirection(tmpSort[1],tmpAscending)) then
             WrongSort(tmp)
          else
          begin
            ASort.Add(tmpData,tmpAscending,GuessIgnoreCase(tmpSort));
            if OwnedData<>nil then
               ASort.Items[High(ASort.Items)].OwnedData:=OwnedData;
          end;
        end;
      end
      else
        WrongSort(tmp);
    end;
end;

class function TSQLParser.FindAggregate(var S:String; out Agg:TAggregate):Boolean;
var tmp : String;
begin
  if not GetFunction(S,tmp) then
     Exit(False);

  // SQL abbreviations for TeeBI's Minimum, Maximum and Average measures.
  if SameText(tmp,'MIN') then Agg:=TAggregate.Minimum
  else if SameText(tmp,'MAX') then Agg:=TAggregate.Maximum
  else if SameText(tmp,'AVG') then Agg:=TAggregate.Average
  else Exit(TAggregate.FromString(tmp,Agg));

  result:=True;
end;

class function TSQLParser.FindGroupByPart(var S:String; out APart:TDateTimePart):Boolean;
var tmp,Argument : String;
begin
  Argument:=S;
  result:=GetFunction(Argument,tmp) and TDateTimePart.FromString(tmp,APart);
  if result then
     S:=Argument;
end;

class function TSQLParser.DataFrom(const AProvider:TDataProvider): TDataItem;
begin
  if AProvider=nil then
     result:=nil
  else
     result:=TDataItem.Create(AProvider);
end;

function TSQLParser.Calculate(const ErrorProc:TBIErrorProc=nil): TDataItem;
begin
  result:=DataFrom(Parse(ErrorProc));
end;

function UnBracket(const S:String):String;
begin
  if (Copy(S,1,1)='{') and (Copy(S,Length(S),1)='}') then
     result:=Copy(S,2,Length(S)-2)
  else
     result:=S;
end;

class function TSQLParser.DataOf(const AParent:TDataItem; const AData:String; out AExp:TExpression):TDataItem;

  // The expression parser resolves registered functions and their arguments.
  // Never look up a whole call or calculation as an external store origin.
  function IsFormula(const S:String):Boolean;
  var I:Integer;
  begin
    if (S='') or IsQuoted(S) or
       ((S[1]='{') and (Pos('}',S)=Length(S))) or
       ((Length(S)>2) and (S[Length(S)]='*') and (S[Length(S)-1]='.')) then
       Exit(False);

    for I:=1 to Length(S) do
      case S[I] of
        '|': Exit(False); // explicit store path
        '(','''': Exit(True);
        '+','-','*','/','^','=','<','>': Exit(Pos('|',S)=0);
      end;
    result:=False;
  end;

  function TryFindSubData(AParent:TDataItem; AName:String):TDataItem;
  var i : Integer;
      tmpExp : TExpression;
      tmp : String;
  begin
    result:=nil;

    i:=Pos('.',AName);

    if i>0 then
    begin
      AParent.Load;

      repeat
        i:=Pos('.',AName);

        if i>0 then
        begin
          tmp:=Copy(AName,1,i-1);

          AParent:=DataOf(AParent,tmp,tmpExp);

          if AParent=nil then
          begin
            tmpExp.Free;
            Exit;
          end
          else
             Delete(AName,1,i);
        end;

      until i=0;

      if AName<>'' then
         AParent:=DataOf(AParent,AName,tmpExp);

      result:=AParent;
    end;
  end;

var tmpData : TDataItem;
    tmpS : String;

    {$IFDEF FPC}
    tmp : TSQLParser;
    {$ENDIF}
begin
  AExp:=nil;

  if AData='*' then Exit(AParent);

  result:=nil;
  if (AParent<>nil) and not IsFormula(AData) then
  begin
    tmpS:=UnBracket(AData);
    result:=TryFindSubData(AParent,tmpS);
    if result=nil then
       result:=TSQLParser.DataFromString(AParent,tmpS);
  end;

  if result=nil then
  begin
    tmpData:=AParent;

    {$IFDEF FPC}
    tmp:=TSQLParser.Create(nil,'');
    try
      AExp:=TDataExpression.FromString(tmpData,AData,tmp.SkipError);
    finally
      tmp.Free;
    end;
    {$ELSE}
    AExp:=TDataExpression.FromString(tmpData,AData,SkipError);
    {$ENDIF}

    if AExp is TDataItemExpression then
    begin
      result:=TDataItemExpression(AExp).Data;
      AExp.Free;
      AExp:=nil;
    end;
  end;
end;

function TSQLParser.ErrorProc(const APos:Integer; const AMessage:String):Boolean;
begin
  result:=CallDoError(Self,AMessage);
end;

// Keep subqueries opaque to the scalar expression tokenizer, including their
// quotes and nested parentheses. Only uncorrelated WHERE subqueries are bound.
function TSQLParser.ExtractScalars(const S:String):String;
var I,J,K : Integer;
    Quote : Char;
begin
  result:=S;
  if Pos('SELECT',UpperCase(S))=0 then Exit;

  ScalarPrefix:='BI_Scalar_';
  while Pos(UpperCase(ScalarPrefix),UpperCase(S))>0 do
     ScalarPrefix:=ScalarPrefix+'_';

  Quote:=#0;
  I:=1;
  while I<=Length(result) do
  begin
    if Quote<>#0 then
    begin
      if result[I]=Quote then Quote:=#0;
    end
    else
    case result[I] of
      '"','''': Quote:=result[I];
      '{': Quote:='}';
      '(':
        begin
          J:=I+1;
          while (J<=Length(result)) and (result[J]<=' ') do Inc(J);
          if SameText(Copy(result,J,6),'select') and (J+6<=Length(result)) and
             (result[J+6]<=' ') then
          begin
            K:=FunctionClose(result,I);
            if K=0 then raise ESQLParser.Create('Unclosed scalar subquery');
            ScalarSQL.Append(Copy(result,J,K-J));
            Delete(result,I,K-I+1);
            Insert(ScalarPrefix+IntToStr(High(ScalarSQL)),result,I);
          end;
        end;
    end;
    Inc(I);
  end;
end;

function TSQLParser.ScalarExpression(const SQL:String):TExpression;
var Nested : TSQLParser;
    Data : TDataItem;
begin
  Nested:=TSQLParser.Create(FData,SQL);
  try
    Nested.OnGetData:=FOnGetData;
    Data:=Nested.Calculate(FError);
    try
      if Data=nil then raise ESQLParser.Create('Invalid scalar subquery');
      Data.Load(True);
      if (Data.Items.Count<>1) or (Data.Count>1) or Data.Items[0].AsTable then
         raise ESQLParser.Create('Scalar subquery requires one column and at most one row');
      if Data.Count=0 then Exit(TNullExpression.Create);

      with Data.Items[0] do
        if Missing[0] then result:=TNullExpression.Create
        else
        case Kind of
          dkInt32: result:=TIntegerExpression.Create(Int32Data[0]);
          dkInt64: result:=TIntegerExpression.Create(Int64Data[0]);
         dkSingle: result:=TFloatExpression.Create(SingleData[0]);
         dkDouble: result:=TFloatExpression.Create(DoubleData[0]);
       dkExtended: result:=TFloatExpression.Create(ExtendedData[0]);
           dkText: result:=TTextExpression.Create(TextData[0]);
       dkDateTime: result:=TDateTimeExpression.Create(DateTimeData[0]);
        dkBoolean: result:=TBooleanExpression.Create(BooleanData[0]);
        else
          raise ESQLParser.Create('Unsupported scalar type');
        end;
    finally
      Data.Free;
    end;
  finally
    Nested.Free;
  end;
end;

function TSQLParser.ResolveWithAliases(const S:String; IsFunction:Boolean):TExpression;
var
  Item : TDataCursorItem;
  I : Integer;
  Name : String;
begin
  if IsFunction then
  begin
    result:=TDataFunctions.TryParse(S);
    if result=nil then
       ErrorProc(-1,Format(BIMsg_ExpressionFunctionMissing,[S]));
  end
  else
  begin
    Name:=UnBracket(S);
    for I:=0 to High(ScalarSQL) do
        if SameText(Name,ScalarPrefix+IntToStr(I)) then
           Exit(ScalarExpression(ScalarSQL[I]));

    for Item in IAliasItems do
        if Item.Active and (Item.Name<>'') and SameText(Item.Name,Name) then
        begin
          if Item.Data is TExpressionColumn then
             Exit(TExpression.Clone(TExpressionColumn(Item.Data).Expression));

          Exit(TDataItemExpression.Create(Item.Data));
        end;

    result:=TDataExpression.Resolver(IAliasData,S,ErrorProc);
  end;
end;

function TSQLParser.ParseWhere(const AData:TDataItem; const AWhere:String;
                               const SelectItems:TDataCursorItems):TExpression;
var Predicate : String;
begin
  Predicate:=FilterExpression(ExtractScalars(AWhere));
  if (SelectItems=nil) and (ScalarSQL=nil) then
     Exit(TDataFilter.FromString(AData,Predicate,ErrorProc));

  try
    result:=TDataFilter.VerifyLogical(ParseWithAliases(AData,Predicate,SelectItems),AWhere,ErrorProc);
  finally
    ScalarSQL:=nil;
  end;
end;

function TSQLParser.ParseWithAliases(const AData:TDataItem; const Expression:String;
                                     const SelectItems:TDataCursorItems):TExpression;
begin
  IAliasData:=AData;
  IAliasItems:=SelectItems;
  try
    result:=TExpression.FromString(Expression,ResolveWithAliases,ErrorProc);
  finally
    IAliasItems:=nil;
    IAliasData:=nil;
  end;
end;

function UnParen(const S:String):String;
begin
  result:=Trim(S);

  while (Copy(result,1,1)='(') and (Copy(result,Length(result),1)=')') do
    result:=Trim(Copy(result,2,Length(result)-2));
end;

type
  TSummaryAccess=class(TSummary);
  TDataCursorAccess=class(TDataCursor);

// The general expression parser consumes the entire right operand. Make SQL
// precedence and left associativity explicit before handing it the formula.
// Rewrite nested CASE expressions before extracting aggregate calls.
function RewriteCases(const S:String):String;
var P:Integer;
    Token:String;

  function ReadCase:String; forward;

  function Part(const Inside:Boolean):String;
  var Start,First:Integer;
      Q:Char;
  begin
    Start:=P;
    result:='';
    while P<=Length(S) do
      case S[P] of
        '''','"','{','[':
          begin
            Q:=S[P];
            if Q='{' then Q:='}' else if Q='[' then Q:=']';
            Inc(P);
            while (P<=Length(S)) and (S[P]<>Q) do Inc(P);
            Inc(P);
          end;
        'a'..'z','A'..'Z','0'..'9','_':
          begin
            First:=P;
            repeat Inc(P) until (P>Length(S)) or
              not CharInSet(S[P],['a'..'z','A'..'Z','0'..'9','_']);
            Token:=UpperCase(Copy(S,First,P-First));
            if (Token='CASE') and (P<=Length(S)) then
            begin
              result:=result+Copy(S,Start,First-Start)+ReadCase;
              Start:=P;
            end
            else if Inside and ((Token='WHEN') or (Token='THEN') or
                     (Token='ELSE') or (Token='END')) then
              Exit(Trim(result+Copy(S,Start,First-Start)));
          end;
      else Inc(P);
      end;
    if Inside then raise ESQLParser.Create('Missing CASE END');
    result:=result+Copy(S,Start,Length(S));
  end;

  function ReadCase:String;
  var Item:String;
    procedure Append;
    begin
      Item:=Part(True);
      if Item='' then raise ESQLParser.Create('Missing CASE expression');
      result:=result+Item+',';
    end;
  begin
    Item:=Part(True);
    if Token<>'WHEN' then raise ESQLParser.Create('Expected CASE WHEN');
    result:='SQLCase(';
    if Item<>'' then result:=result+Item+',';
    while Token='WHEN' do
    begin
      Append;
      if Token<>'THEN' then raise ESQLParser.Create('Expected THEN');
      Append;
    end;
    if Token='ELSE' then Item:=Part(True) else Item:='NULL';
    if (Token<>'END') or (Item='') then raise ESQLParser.Create('Invalid CASE ending');
    result:=result+Item+')';
  end;

begin
  if Pos('CASE',UpperCase(S))=0 then Exit(S);
  P:=1;
  result:=Part(False);
end;

function NeedsScalarParsing(const S:String):Boolean;
var U:String;
begin
  U:=UpperCase(S);
  result:=(Pos('SQLCASE(',U)>0) or (Pos('||',S)>0) or (Pos('CAST(',U)>0) or (Pos('REPLACE(',U)>0) or
          (Pos('INSTR(',U)>0) or (Pos('SUBSTR(',U)>0);
end;

function SQLFunctionCall(const S:String):String;
var Opening,Start,I:Integer;
    Func,Args,Item,Target:String;
    Parser:TSQLParser;
    Items:TTextArray;
begin
  Opening:=Pos('(',S);
  if (Opening<2) or (FunctionClose(S,Opening)<>Length(S)) then Exit(S);
  Func:=Trim(Copy(S,1,Opening-1));
  if not CharInSet(Func[1],['A'..'Z','a'..'z','_']) then Exit(S);
  Args:=Trim(Copy(S,Opening+1,Length(S)-Opening-1));
  Parser:=TSQLParser.Create(nil,Args);
  try
    if SameText(Func,'CAST') then
    begin
      // NextIdent keeps nested functions and quoted text intact.
      repeat
        Start:=Parser.IPos;
        Item:=Parser.NextIdent;
      until (Item='') or SameText(Item,'AS');
      if Item='' then raise ESQLParser.Create('CAST requires AS and a type');
      Item:=Trim(Copy(Args,1,Start-1));
      Target:=UpperCase(Parser.NextIdent);
      if (Item='') or not Parser.EndOfText then raise ESQLParser.Create('Invalid CAST');
      if Target='INT' then Target:='INTEGER';
      if (Target<>'INTEGER') and (Target<>'REAL') and (Target<>'TEXT') and (Target<>'NUMERIC') then
         raise ESQLParser.Create('Unsupported CAST type '+Target);
      Exit('SQL'+Target+'('+GroupSQLExpression(Item)+')');
    end;
    if SameText(Func,'REPLACE') then Func:='SQLReplace';
    Items:=Parser.GetExpressions;
    if not Parser.EndOfText then raise ESQLParser.Create('Invalid arguments to '+Func);
    result:=Func+'(';
    for I:=0 to High(Items) do
    begin
      if I>0 then result:=result+',';
      result:=result+GroupSQLExpression(Items[I]);
    end;
    result:=result+')';
  finally
    Parser.Free;
  end;
end;

function GroupSQLExpression(const S:String; const Predicate:Boolean):String;
var I,Split,Closing,Priority,Width,RangeAt,Separator,ListAt,LikeAt,EscapeAt,IsAt : Integer;
    Previous,Quote : Char;

  function NullTest:String;
  var Tail : String;
      Negated : Boolean;
  begin
    Tail:=Trim(Copy(S,IsAt+2,Length(S)));
    Negated:=(Length(Tail)>3) and SameText(Copy(Tail,1,3),'NOT') and (Tail[4]<=' ');
    if Negated then Tail:=Trim(Copy(Tail,4,Length(Tail)));
    if not SameText(Tail,'NULL') then
       raise ESQLParser.Create('Expected IS NULL or IS NOT NULL');
    result:='SQLNullTest('+GroupSQLExpression(Trim(Copy(S,1,IsAt-1)))+','+
            IntToStr(Ord(Negated))+')';
    if Predicate then result:='('+result+' = 1)';
  end;

  function LeftOperand(const Position:Integer; out Negated:Boolean):String;
  begin
    result:=Trim(Copy(S,1,Position-1));
    Negated:=(Length(result)>3) and SameText(Copy(result,Length(result)-2,3),'NOT') and
             ((result[Length(result)-3]<=' ') or (result[Length(result)-3]=')'));
    if Negated then result:=TrimRight(Copy(result,1,Length(result)-3));
  end;

  function LikeExpression:String;
  var Subject,Pattern,Marker : String;
      Negated : Boolean;
  begin
    Subject:=LeftOperand(LikeAt,Negated);
    if EscapeAt=0 then
       Pattern:=Trim(Copy(S,LikeAt+4,Length(S)))
    else
    begin
      Pattern:=Trim(Copy(S,LikeAt+4,EscapeAt-LikeAt-4));
      Marker:=Trim(Copy(S,EscapeAt+6,Length(S)));
      if Marker='' then raise ESQLParser.Create('Missing ESCAPE character');
    end;
    if (Subject='') or (Pattern='') then raise ESQLParser.Create('Expected value LIKE pattern');
    result:='SQLLike('+GroupSQLExpression(Subject)+','+GroupSQLExpression(Pattern)+','+
            IntToStr(Ord(Negated));
    if EscapeAt<>0 then result:=result+','+GroupSQLExpression(Marker);
    result:=result+')';
    if Predicate then result:='('+result+' = 1)';
  end;

  function ListExpression:String;
  var Subject,Args,Item,Values : String;
      Negated,HasNull : Boolean;
      Parser : TSQLParser;
      Items : TTextArray;
  begin
    Subject:=LeftOperand(ListAt,Negated);
    Args:=Trim(Copy(S,ListAt+2,Length(S)));
    if (Subject='') or (Args='') or (Args[1]<>'(') or (FunctionClose(Args,1)<>Length(Args)) then
       raise ESQLParser.Create('Expected IN (value, ...)');
    Parser:=TSQLParser.Create(nil,Trim(Copy(Args,2,Length(Args)-2)));
    try
      Items:=Parser.GetExpressions;
      if not Parser.EndOfText then
         raise ESQLParser.Create('Unsupported IN list or subquery');
    finally
      Parser.Free;
    end;
    Values:='';
    HasNull:=False;
    for Item in Items do
      if SameText(Item,'NULL') then HasNull:=True
      else Values:=Values+','+GroupSQLExpression(Item);
    result:='SQLInList('+GroupSQLExpression(Subject)+','+IntToStr(Ord(Negated))+','+
            IntToStr(Ord(HasNull))+Values+')';
    if Predicate then result:='('+result+' = 1)';
  end;

  function RangeExpression:String;
  var Subject,Lower,Upper : String;
      Negated : Boolean;
  begin
    if Separator=0 then
       raise ESQLParser.Create('Missing AND in BETWEEN expression');
    Subject:=LeftOperand(RangeAt,Negated);
    Lower:=Trim(Copy(S,RangeAt+7,Separator-RangeAt-7));
    Upper:=Trim(Copy(S,Separator+3,Length(S)));
    if (Subject='') or (Lower='') or (Upper='') then
       raise ESQLParser.Create('Expected value BETWEEN lower AND upper');
    result:='SQLBetween('+GroupSQLExpression(Subject)+','+GroupSQLExpression(Lower)+','+
            GroupSQLExpression(Upper)+','+IntToStr(Ord(Negated))+')';
    if Predicate then result:='('+result+' = 1)';
  end;

  procedure OperatorAt(const Level,Size:Integer);
  begin
    if Level<=Priority then
    begin
      Priority:=Level;
      Split:=I;
      Width:=Size;
    end;
    Inc(I,Size-1);
  end;

  function Keyword(const Word:String):Boolean;
  begin
    result:=((I=1) or (S[I-1]<=' ') or (S[I-1]=')')) and
            SameText(Copy(S,I,Length(Word)),Word) and
            ((I+Length(Word)>Length(S)) or (S[I+Length(Word)]<=' ') or
             (S[I+Length(Word)]='('));
  end;

begin
  Priority:=6;
  RangeAt:=0;
  IsAt:=0;
  ListAt:=0;
  LikeAt:=0;
  EscapeAt:=0;
  Separator:=0;
  Width:=0;
  I:=1;
  Split:=0;
  Previous:=#0;
  while I<=Length(S) do
  begin
    case S[I] of
      '(':
        begin
          Closing:=FunctionClose(S,I);
          if Closing=0 then raise ESQLParser.Create('Unclosed expression: '+S);
          if (I=1) and (Closing=Length(S)) then
             Exit('('+GroupSQLExpression(Trim(Copy(S,2,Closing-2)),Predicate)+')');
          I:=Closing;
        end;
      '''','"','{':
        begin
          Quote:=S[I];
          if Quote='{' then Quote:='}';
          Inc(I);
          while (I<=Length(S)) and (S[I]<>Quote) do Inc(I);
          if I>Length(S) then raise ESQLParser.Create('Unclosed quote: '+S);
        end;
      'o','O': if Keyword('or') then OperatorAt(1,2);
      'l','L': if (I>1) and Keyword('like') then LikeAt:=I;
      'e','E': if (LikeAt>0) and Keyword('escape') then EscapeAt:=I;
      'i','I': if (I>1) and Keyword('is') then IsAt:=I
               else if Keyword('in') and (I>1) and
                  (Copy(TrimLeft(Copy(S,I+2,Length(S))),1,1)='(') then
                  ListAt:=I;
      'b','B': if Keyword('between') and (I>1) then
               begin
                 RangeAt:=I;
                 Separator:=0;
                 Inc(I,6);
               end;
      'a','A': if Keyword('and') then
                 if (RangeAt>0) and (Separator=0) then
                 begin
                   Separator:=I;
                   Inc(I,2);
                 end
                 else OperatorAt(2,3);
      '<','>','=':
        if (I<Length(S)) and ((S[I+1]='=') or ((S[I]='<') and (S[I+1]='>'))) then
           OperatorAt(3,2)
        else
           OperatorAt(3,1);
      '+','-':
        if not CharInSet(Previous,[#0,'+','-','*','/','=','<','>']) and
           not ((I>2) and CharInSet(Previous,['e','E']) and CharInSet(S[I-2],['0'..'9'])) then
           OperatorAt(4,1);
      '*','/': OperatorAt(5,1);
      '|': if (I<Length(S)) and (S[I+1]='|') then OperatorAt(6,2);
    end;
    if S[I]>' ' then Previous:=S[I];
    Inc(I);
  end;
  if (Priority>2) and SameText(Copy(S,1,4),'NOT ') then
     Exit('(not ('+GroupSQLExpression(Trim(Copy(S,5,Length(S))),True)+'))');
  if (IsAt>0) and (Priority>2) then Exit(NullTest);
  if (RangeAt>0) and (Priority>2) then Exit(RangeExpression);
  if (ListAt>0) and (Priority>2) then Exit(ListExpression);
  if (LikeAt>0) and (Priority>2) then Exit(LikeExpression);
  if Split=0 then
  begin
    if NeedsScalarParsing(S) then Exit(SQLFunctionCall(S));
    Exit(S);
  end;
  if S[Split]='|' then
     Exit('SQLConcat('+GroupSQLExpression(Trim(Copy(S,1,Split-1)))+','+
          GroupSQLExpression(Trim(Copy(S,Split+2,Length(S))))+')');
  result:='('+GroupSQLExpression(Trim(Copy(S,1,Split-1)),Priority<=2)+' '+Copy(S,Split,Width)+' '+
               GroupSQLExpression(Trim(Copy(S,Split+Width,Length(S))),Priority<=2)+')';
end;

function HasSQLPredicate(const S:String):Boolean;
var Text : String;
    I,J : Integer;
begin
  Text:=UpperCase(S);
  if NeedsScalarParsing(S) then Exit(True);
  if (Pos('BETWEEN',Text)>0) or (Pos('LIKE',Text)>0) or (Pos('NULL',Text)>0) then Exit(True);
  I:=Pos('IN',Text);
  while I>0 do
  begin
    if (I>1) and ((Text[I-1]<=' ') or (Text[I-1]=')')) then
    begin
      J:=I+2;
      while (J<=Length(Text)) and (Text[J]<=' ') do Inc(J);
      if (J<=Length(Text)) and (Text[J]='(') then Exit(True);
    end;
    I:=Pos('IN',Text,I+2);
  end;
  result:=False;
end;

class function TSQLParser.FilterExpression(const S:String):String;
begin
  result:=RewriteCases(S);
  if HasSQLPredicate(result) then result:=GroupSQLExpression(result,True);
end;

class function TSQLParser.NormalizeExpression(const S:String):String;
begin
  result:=GroupSQLExpression(RewriteCases(S));
end;

class procedure TSQLParser.Project(const Summary:TSummary; const Rows,AData:TDataItem);
var Parser:TSQLParser;
    Projection:TDataSelect;
    I:Integer;
    Column:TDataItem;
    Expr:TExpression;
    Formula,Condition:String;
begin
  Projection:=TDataSelect.Create(nil);
  try
    for I:=0 to Summary.Calculated.Count-1 do
    begin
      Formula:=Summary.Calculated.Expressions[I];
      Column:=Rows.Items.Find(Formula);
      if Column<>nil then
         Projection.Add(Column)
      else
      begin
        Expr:=TDataExpression.FromString(Rows,GroupSQLExpression(Formula));
        if Expr=nil then raise ESQLParser.Create('Invalid summary expression: '+Formula);
        Projection.Add(Expr,True);
      end;
      Projection.Items[I].Name:=Summary.Calculated.Names[I];
    end;
    Parser:=TSQLParser.Create(Rows,'');
    try
      Condition:=Summary.Having.ToString;
      if Condition<>'' then
         TDataCursorAccess(Projection).SetDirectFilter(Parser.ParseWhere(Rows,GroupSQLExpression(Condition,True),Projection.Items));
      ParseSort(Rows,Projection.SortBy,Summary.Calculated.OrderBy,True,nil,Projection.Items,True);
      Projection.Start:=Summary.Start;
      if Summary.Limit>0 then Projection.Max:=Summary.Limit;
      if Summary.Limit=0 then TDataCursorAccess(Projection).SetDirectFilter(TBooleanExpression.Create(False));
      Projection.Calculate(AData);
    finally
      Parser.Free;
    end;
  finally
    Projection.Free;
  end;
end;

function TSQLParser.Parse(const ErrorProc:TBIErrorProc=nil): TDataProvider;
var
  tmpSum : TSummary;
  HasColumns : Boolean;
  Layouts : array of TGroupByLayout;
  Expressions, Aliases, Formulas, OutputNames, GroupNames : TTextArray;
  tmpFrom,
  tmpOwnedFrom : TDataArray;

  function ExtractAlias(var Expression:String; out AliasName:String):Boolean;
  var
    Parser : TSQLParser;
    Token : String;
    TokenStart : Integer;
  begin
    result:=True;
    AliasName:='';
    Parser:=TSQLParser.Create(nil,Expression);
    try
      while not Parser.EndOfText do
      begin
        TokenStart:=Parser.IPos;
        Token:=Parser.NextIdent;
        if SameText(Token,'as') then
        begin
          AliasName:=UnBracket(Parser.NextIdent);
          Expression:=Trim(Copy(Expression,1,TokenStart-1));
          result:=(AliasName<>'') and (Expression<>'') and Parser.EndOfText;
          if not result then
             DoError('Invalid SELECT alias');
          Exit;
        end;
      end;
    finally
      Parser.Free;
    end;
  end;

  function ParseAliases:Boolean;
  var t, Previous : Integer;
  begin
    SetLength(Aliases,Length(Expressions));
    for t:=0 to High(Expressions) do
    begin
      if not ExtractAlias(Expressions[t],Aliases[t]) then
         Exit(False);

      if Aliases[t]<>'' then
         for Previous:=0 to t-1 do
             if SameText(Aliases[Previous],Aliases[t]) then
             begin
               DoError('Duplicate SELECT alias: '+Aliases[t]);
               Exit(False);
             end;
    end;

    result:=True;
  end;

  function FirstFrom:TDataItem;
  begin
    if Length(tmpFrom)>0 then
       result:=tmpFrom[0]
    else
    if FData=nil then
    begin
      DoError('Missing from clause');
      result:=nil; // skip warning
    end
    else
      result:=FData;
  end;

  function CreateGroup(const S:String):TGroupBy;
  var tmp : TDataItem;
      tmpExp : TExpression;
  begin
    if NeedsScalarParsing(S) then
       Exit(tmpSum.AddGroupBy(TDataExpression.FromString(FirstFrom,GroupSQLExpression(S))));
    tmp:=DataOf(FirstFrom,S,tmpExp);

    if tmp=nil then
    begin
      if tmpExp=nil then
      begin
        DoError('Cannot find data: '+S);
        result:=nil;
      end
      else
         result:=tmpSum.AddGroupBy(tmpExp);
    end
    else
      result:=tmpSum.AddGroupBy(tmp);
  end;

  procedure AddGroupBy(var AGroup:String; Layout:TGroupByLayout);
  var Part : TDateTimePart;
      Group : TGroupBy;
      Histogram,IncludeNulls : Boolean;
      I:Integer;
      Selected:String;

    function Unwrap(const Name:String):Boolean;
    var Arg,Func : String;
    begin
      Arg:=AGroup;
      result:=GetFunction(Arg,Func) and SameText(Func,Name) and
              (FunctionClose(AGroup,Pos('(',AGroup))=Length(AGroup));
      if result then AGroup:=Trim(Arg);
    end;

  begin
    if NeedsScalarParsing(AGroup) or not TSQLParser.FindGroupByPart(AGroup,Part) then
       Part:=TDateTimePart.None;
    if Unwrap('BI_ROWS') then Layout:=TGroupByLayout.Rows
    else if Unwrap('BI_ITEMS') then Layout:=TGroupByLayout.Items;
    Histogram:=Unwrap('BI_HISTOGRAM');
    IncludeNulls:=not Unwrap('BI_NON_NULL');

    Selected:=AGroup;
    if Part<>TDateTimePart.None then Selected:=Part.ToCode+'('+Selected+')';
    Group:=CreateGroup(AGroup);
    if Group<>nil then
    begin
      Group.IncludeNulls:=IncludeNulls;
      Group.DatePart:=Part;
      Group.Layout:=Layout;
      Group.Histogram.Active:=Histogram;
      if Formulas=nil then
         for I:=0 to High(Expressions) do
             if SameText(Expressions[I],Selected) and (Aliases[I]<>'') then
             begin
               Group.Name:=Aliases[I];
               Break;
             end;
    end;
  end;

var
  OrderBy,
  Groups,
  FromData : TTextArray;

  Offset,
  Limit : TInteger;

  Having,
  Where : String;

  // Read orientation before resolving GROUP BY aliases and ordinals.
  procedure ReadLayouts;
  var I,P:Integer;
      S,Axis:String;
      Explicit:Boolean;
  begin
    Explicit:=False;
    SetLength(Layouts,Length(Groups));
    for I:=0 to High(Groups) do
    begin
      S:=Groups[I];
      P:=LastDelimiter(' ',S);
      if P<2 then Continue;
      Axis:=Copy(S,P+1,MaxInt);
      if not (SameText(Axis,'ROWS') or SameText(Axis,'COLUMNS')) then Continue;
      if CharInSet(S[P-1],['+','-','*','/','%','=']) then Continue;
      if SameText(Axis,'ROWS') then Layouts[I]:=TGroupByLayout.Rows
      else
      begin
        Layouts[I]:=TGroupByLayout.Items;
        HasColumns:=True;
      end;
      Explicit:=True;
      Groups[I]:=Trim(Copy(S,1,P-1));
      P:=LastDelimiter(' ',Groups[I]);
      if P>0 then
      begin
        Axis:=Copy(Groups[I],P+1,MaxInt);
        if SameText(Axis,'ROWS') or SameText(Axis,'COLUMNS') then
           raise ESQLParser.Create('Only one layout per GROUP BY dimension');
      end;
    end;
    // Keep TeeBI's automatic layout for legacy queries without suffixes.
    if Explicit then
       for I:=0 to High(Layouts) do
           if Layouts[I]=TGroupByLayout.Automatic then Layouts[I]:=TGroupByLayout.Rows;
  end;

  procedure ParseText;
  type
    TClause=(FromClause,GroupClause,SortClause,WhereClause,HavingClause,LimitClause,OffsetClause);
  var
    Seen : set of TClause;

    procedure CheckClause(const Clause:TClause; const Name:String);
    begin
      if Clause in Seen then
         DoError('Duplicate '+Name+' clause');

      Include(Seen,Clause);
    end;

    function RequiredList(const Name:String):TTextArray;
    begin
      result:=GetExpressions;
      if Length(result)=0 then
         DoError('Missing expression after '+Name);
    end;

    function RequiredExpression(const Name:String):String;
    begin
      result:=GetExpression;
      if result='' then
         DoError('Missing expression after '+Name);
    end;

    function PageValue(const AClause,S:String):TInteger;
    var Value : Int64;
    begin
      if not TryStrToInt64(Trim(S),Value) then
      begin
        DoError(AClause+' must be an integer');
        Exit(0);
      end;
      if Value<0 then Exit(-1);
      if Value>High(TInteger) then Exit(High(TInteger));
      result:=Value;
    end;

    procedure ParseLimit;
    var Values : TTextArray;
    begin
      Values:=RequiredList('LIMIT');
      case Length(Values) of
        1: Limit:=PageValue('LIMIT',Values[0]);
        2: begin
             // SQLite LIMIT offset, count reverses the order of the arguments.
             CheckClause(OffsetClause,'OFFSET');
             Offset:=PageValue('OFFSET',Values[0]);
             Limit:=PageValue('LIMIT',Values[1]);
           end;
      else
        DoError('Expected LIMIT count or LIMIT offset, count');
      end;
    end;

  begin
    Seen:=[];
    if not EndOfText then
    repeat
      if Optional('from') then
      begin
        CheckClause(FromClause,'FROM');
        // Generated SQL can have an unnamed source supplied by the caller.
        if FData=nil then
           FromData:=RequiredList('FROM')
        else
           FromData:=GetExpressions;
      end
      else
      if Optional('group') then
      begin
        CheckClause(GroupClause,'GROUP BY');
        if SameText(NextIdent,'by') then
           Groups:=RequiredList('GROUP BY')
        else
           DoError('"By" missing');
      end
      else
      if Optional('order') or Optional('sort') then
      begin
        CheckClause(SortClause,'ORDER BY or SORT BY');
        if SameText(NextIdent,'by') then
           OrderBy:=RequiredList('ORDER BY or SORT BY')
        else
           DoError('"By" missing');
      end
      else
      if Optional('where') then
      begin
        CheckClause(WhereClause,'WHERE');
        Where:=RequiredExpression('WHERE');
      end
      else
      if Optional('having') then
      begin
        CheckClause(HavingClause,'HAVING');
        Having:=RequiredExpression('HAVING');
      end
      else
      if Optional('limit') then
      begin
        CheckClause(LimitClause,'LIMIT');
        ParseLimit;
      end
      else
      if Optional('offset') then
      begin
        CheckClause(OffsetClause,'OFFSET');
        Offset:=PageValue('OFFSET',GetExpression);
      end
      else
      begin
        DoError('Unexpected');
        break;
      end;

    until EndOfText;
  end;

  // Replace aggregate calls with named measures, leaving scalar arithmetic
  // and grouped columns for the second pass. Skip quoted text and identifiers.
  procedure ExtractMeasures;
  var Calls, Fields : TTextArray;
      NeedsProjection : Boolean;
      I, Index : Integer;

    function AliasIndex(const S:String):Integer;
    var J : Integer;
    begin
      for J:=0 to High(Aliases) do
        if (Aliases[J]<>'') and SameText(Aliases[J],S) then Exit(J);
      result:=-1;
    end;

    function MeasureField(const Call:String):String;
    var J : Integer;
    begin
      for J:=0 to High(Calls) do
        if Calls[J]=Call then Exit(Fields[J]);
      result:='BI_Measure_'+IntToStr(Length(Calls));
      Calls.Append(Call);
      Fields.Append(result);
    end;

    function Rewrite(const S:String; const InSelect:Boolean; const InOrder:Boolean=False):String;
    var P, First, Closing, Last : Integer;
        Call, Argument, Field, Suffix, Ident : String;
        Divisor : Extended;
        Quote : Char;
        Agg : TAggregate;
    begin
      result:='';
      P:=1;
      Last:=1;
      while P<=Length(S) do
      begin
        case S[P] of
          '''','"','{':
            begin
              Quote:=S[P];
              if Quote='{' then Quote:='}';
              Inc(P);
              while (P<=Length(S)) and (S[P]<>Quote) do Inc(P);
              Inc(P);
            end;
          '!':
            begin
              if (P<Length(S)) and (S[P+1]='=') then
              begin
                NeedsProjection:=True;
                result:=result+Copy(S,Last,P-Last)+'<>';
                Inc(P);
                Last:=P+1;
              end;
              Inc(P);
            end;
          'A'..'Z','a'..'z','_':
            begin
              First:=P;
              repeat
                Inc(P);
              until (P>Length(S)) or not CharInSet(S[P],['A'..'Z','a'..'z','0'..'9','_']);
              Ident:=Copy(S,First,P-First);
              while (P<=Length(S)) and (S[P]<=' ') do Inc(P);
              if (P>Length(S)) or (S[P]<>'(') then
              begin
                if not InSelect then
                begin
                  if AliasIndex(Ident)>=0 then
                     NeedsProjection:=NeedsProjection or InOrder
                  else if (Groups=nil) and (Length(Calls)>0) and
                          (FirstFrom.Items.Find(Ident)<>nil) then
                  begin
                    // A bare column in an ungrouped HAVING uses the first input row.
                    NeedsProjection:=True;
                    Field:=MeasureField('First('+Ident+')');
                    result:=result+Copy(S,Last,First-Last)+Field;
                    Last:=First+Length(Ident);
                  end;
                end;
                Continue;
              end;
              Closing:=FunctionClose(S,P);
              if Closing=0 then raise ESQLParser.Create('Unclosed function: '+S);
              Call:=Copy(S,First,Closing-First+1);
              Argument:=Call;
              if not FindAggregate(Argument,Agg) then
              begin
                Inc(P);
                Continue;
              end;

              // Preserve the plain TSummary path for SUM(field)/constant.
              if InSelect and (First=1) and (Agg=TAggregate.Sum) and (Closing<Length(S)) then
              begin
                Suffix:=Trim(Copy(S,Closing+1,Length(S)));
                if (Copy(Suffix,1,1)='/') and
                   TryStrToFloat(Trim(Copy(Suffix,2,Length(Suffix))),Divisor) then
                begin
                  if Divisor=0 then DoError('SUM division requires a nonzero numeric constant');
                  Call:='SUM(('+Argument+') / ('+Trim(Copy(Suffix,2,Length(Suffix)))+'))';
                  Expressions[I]:=Call;
                  Closing:=Length(S);
                end;
              end;

              if not InSelect or (First>1) or (Closing<Length(S)) then NeedsProjection:=True;
              Field:=MeasureField(Call);
              result:=result+Copy(S,Last,First-Last)+Field;
              P:=Closing+1;
              Last:=P;
            end;
        else
          Inc(P);
        end;
      end;
      result:=result+Copy(S,Last,Length(S));
    end;

  var FilterText : String;
      SortText : TTextArray;
  begin
    NeedsProjection:=False;
    SetLength(Formulas,Length(Expressions));
    for I:=0 to High(Expressions) do
      Formulas[I]:=Rewrite(Expressions[I],True);

    SetLength(GroupNames,Length(Groups));
    for I:=0 to High(Groups) do
    begin
      if TryStrToInt(Groups[I],Index) then
      begin
        if (Index<1) or (Index>Length(Expressions)) then
           raise ESQLParser.Create('GROUP BY position out of range');
        Dec(Index);
      end
      else
        Index:=AliasIndex(UnBracket(Groups[I]));

      if Index<0 then
      begin
        for Index:=0 to High(Expressions) do
          if (Aliases[Index]<>'') and SameText(Expressions[Index],Groups[I]) then
             if (Copy(Groups[I],1,1)='(') and (I=Index) then
                GroupNames[I]:=Aliases[Index]
             else if not HasColumns then
                NeedsProjection:=True;
        Continue;
      end;
      if Formulas[Index]<>Expressions[Index] then
         raise ESQLParser.Create('Cannot group by an aggregate');
      Groups[I]:=Expressions[Index];
      if FirstFrom.Items.Find(UnBracket(Groups[I]))=nil then
      begin
        GroupNames[I]:='BI_Group_'+IntToStr(I);
        Formulas[Index]:=GroupNames[I];
        NeedsProjection:=True;
      end
      else if not HasColumns and (Aliases[Index]<>'') then NeedsProjection:=True;
    end;

    // Include measures used only by HAVING or ORDER BY in the summary.
    // The final projection hides them from the SELECT result.
    FilterText:=Rewrite(Having,False);
    for I:=0 to High(OrderBy) do SortText.Append(Rewrite(OrderBy[I],False,True));
    if not NeedsProjection or ((Calls=nil) and (Groups=nil)) then
    begin
      Formulas:=nil;
      Exit;
    end;

    if Calls=nil then MeasureField('count(*)');
    Having:=FilterText;
    OrderBy:=SortText;
    OutputNames:=Aliases;
    for I:=0 to High(OutputNames) do
    begin
      if OutputNames[I]='' then OutputNames[I]:=Expressions[I];
      if (Groups=nil) and (FirstFrom.Items.Find(Formulas[I])<>nil) then
         Formulas[I]:=MeasureField('First('+Formulas[I]+')');
    end;
    Expressions:=Calls;
    Aliases:=Fields;
  end;

  procedure TrySummary;
  var t : Integer;
      tmp : String;
      tmpAgg: TAggregate;
      tmpData : TDataItem;
      tmpExp : TExpression;
      tmpFirst : TDataItem;
      Measure : TMeasure;
      ZeroMissing : Boolean;
      ArgumentParser : TSQLParser;
      Arguments : TTextArray;
      PercentileValue : Double;
      Separator:String;
  begin
    tmpFirst:=FirstFrom;

    for t:=Low(Expressions) to High(Expressions) do
    begin
      tmp:=Expressions[t];

      if TSQLParser.FindAggregate(tmp,tmpAgg) then
      begin
        PercentileValue:=90;
        Separator:=',';
        if tmpAgg in [TAggregate.Percentile,TAggregate.GroupConcat] then
        begin
          ArgumentParser:=TSQLParser.Create(nil,tmp);
          try
            Arguments:=ArgumentParser.GetExpressions;
          finally
            ArgumentParser.Free;
          end;

          if Length(Arguments)=2 then
          begin
            tmp:=Arguments[0];
            if tmpAgg=TAggregate.GroupConcat then
            begin
              Separator:=Trim(Arguments[1]);
              if SameText(Separator,'NULL') then Separator:=''
              else if (Length(Separator)>=2) and (Separator[1]='''') and
                      (Separator[Length(Separator)]='''') then
                 Separator:=AnsiDequotedStr(Separator,'''')
              else raise ESQLParser.Create('Expected a quoted GROUP_CONCAT separator');
            end
            else if not TryStrToFloat(Arguments[1],PercentileValue) then
            begin
              DoError('Invalid percentile');
              Exit;
            end;
          end
          else
          if Length(Arguments)<>1 then
          begin
            DoError(tmpAgg.ToString+' requires one or two arguments');
            Exit;
          end;

          if not ((PercentileValue>=0) and (PercentileValue<=100)) then
          begin
            DoError('Percentile must be between 0 and 100');
            Exit;
          end;
        end;

        if tmpSum=nil then
           tmpSum:=TSummary.Create(nil);

        ZeroMissing:=SameText(Copy(tmp,1,8),'BI_ZERO(') and (FunctionClose(tmp,8)=Length(tmp));
        if ZeroMissing then tmp:=Copy(tmp,9,Length(tmp)-9);

        if NeedsScalarParsing(tmp) then
        begin
          tmpData:=nil;
          tmpExp:=TDataExpression.FromString(tmpFirst,GroupSQLExpression(tmp));
        end
        else
           tmpData:=DataOf(tmpFirst,tmp,tmpExp);

        if tmpData=nil then
           if tmpExp=nil then
           begin
             DoError('Missing data. '+tmp);
             break;
           end
           else
              Measure:=tmpSum.AddMeasure(tmpExp,tmpAgg)
        else
           Measure:=tmpSum.AddMeasure(tmpData,tmpAgg);

        if ZeroMissing then Measure.Missing.AsZero:=True;
        if tmpAgg=TAggregate.Percentile then
           Measure.Percentile:=PercentileValue
        else if tmpAgg=TAggregate.GroupConcat then
           Measure.Separator:=Separator;

        if Aliases[t]<>'' then
           Measure.Name:=Aliases[t];
      end
      else
      if tmpSum=nil then
         tmpSum:=TSummary.Create(nil);
    end;

    if tmpSum<>nil then
    begin
      if tmpSum.Measures.Count=0 then
      begin
        // No Measures, it means its not a summary, but a select
        tmpSum.Free;
        tmpSum:=nil;
      end
      else
      begin
        if Formulas=nil then
           TSQLParser.ParseSort(tmpFirst,tmpSum.SortBy,OrderBy,True,CallDoError);

        if Where<>'' then
        begin
          if tmpFrom<>nil then
             tmpData:=tmpFrom[0]
          else
             tmpData:=FData;

          TSummaryAccess(tmpSum).SetDirectFilter(ParseWhere(tmpData,Where));
        end;

        if (Formulas=nil) and (Having<>'') then
           tmpSum.Having.Add(GroupSQLExpression(Having,True));
      end;
    end;
  end;

  function SearchInData(const AName:String):TDataItem;
  begin
    if FData=nil then
       result:=nil
    else
    if SameText(FData.Name,AName) then
       result:=FData
    else
       result:=FData.Items.Find(AName);
  end;

  function ParseFrom:Boolean;
  var t : Integer;
      tmp : TDataItem;
      SourceText : String;
      Nested : TSQLParser;
  begin
    tmpFrom:=nil;

    for t:=Low(FromData) to High(FromData) do
    begin
      tmp:=nil;

      if Assigned(FOnGetData) then
         FOnGetData(FromData[t],tmp);

      SourceText:=FromData[t];
      if (tmp=nil) and (Length(SourceText)>=2) and (SourceText[1]='''') and
         (SourceText[Length(SourceText)]='''') then
      begin
        tmp:=ReadTable(AnsiDequotedStr(SourceText,''''),FText);
        tmpOwnedFrom.Add(tmp);
      end;

      if (tmp=nil) and (FData<>nil) then
         tmp:=SearchInData(UnBracket(FromData[t]));

      if tmp=nil then
      begin
        SourceText:=UnParen(FromData[t]);
        if SourceText<>FromData[t] then
        begin
          Nested:=TSQLParser.Create(FData,SourceText);
          try
            Nested.OnGetData:=FOnGetData;
            tmp:=Nested.Calculate(FError);

            // The returned data owns the nested provider and must live as long as the outer provider.
            if tmp<>nil then
               tmpOwnedFrom.Add(tmp);
          finally
            Nested.Free;
          end;
        end
        else
           tmp:=TStore.OriginToData(nil,'',FromData[t],FError);
      end;

      if tmp=nil then
         Exit(False);

      tmpFrom.Add(tmp);
    end;

    result:=True;
  end;

  function CreateSelect(const ASelect:TDataSelect; const Distinct:Boolean):Boolean;
  var t : Integer;
      tmpData : TDataItem;
      tmpExp : TExpression;
      tmpFirst : TDataItem;
      HasAliases,HasPredicate : Boolean;
  begin
    ASelect.Distinct:=Distinct;

    tmpFirst:=FirstFrom;
    HasAliases:=False;

    for t:=Low(Expressions) to High(Expressions) do
    begin
      HasPredicate:=HasSQLPredicate(Expressions[t]);
      if (HasAliases or HasPredicate) and (Expressions[t]<>'*') and
         (Copy(Expressions[t],Length(Expressions[t])-1,2)<>'.*') then
      begin
        tmpData:=nil;
        if HasPredicate then
           tmpExp:=ParseWithAliases(tmpFirst,GroupSQLExpression(Expressions[t]),ASelect.Items)
        else
           tmpExp:=ParseWithAliases(tmpFirst,Expressions[t],ASelect.Items);
        if tmpExp is TDataItemExpression then
        begin
          tmpData:=TDataItemExpression(tmpExp).Data;
          FreeAndNil(tmpExp);
        end;
      end
      else
         tmpData:=DataOf(tmpFirst,Expressions[t],tmpExp);

      if tmpData=nil then
      begin
        if tmpExp=nil then
        begin
          DoError('Data '+Expressions[t]+' not found');
          Exit(False);
        end
        else
           ASelect.Add(tmpExp,True)
      end
      else
         ASelect.Add(tmpData);

      ASelect.Items[High(ASelect.Items)].Name:=Aliases[t];
      HasAliases:=HasAliases or (Aliases[t]<>'');
    end;

    if Length(tmpFrom)>0 then
       tmpData:=tmpFrom[0]
    else
       tmpData:=FData;

    TSQLParser.ParseSort(tmpData,ASelect.SortBy,OrderBy,True,CallDoError,ASelect.Items,True);

    if Where<>'' then
       TDataCursorAccess(ASelect).SetDirectFilter(ParseWhere(tmpData,Where,ASelect.Items));

    // Cursor Max=0 means unlimited, whereas SQL LIMIT 0 returns no rows.
    if Limit=0 then
       TDataCursorAccess(ASelect).SetDirectFilter(TBooleanExpression.Create(False))
    else if Limit>0 then
       ASelect.Max:=Limit;

    if Offset>0 then
       ASelect.Start:=Offset;

    result:=True;
  end;

  procedure ParseGroups;
  var t : Integer;
  begin
    for t:=Low(Groups) to High(Groups) do
      if GroupNames[t]='' then
         AddGroupBy(Groups[t],Layouts[t])
      else
         with tmpSum.AddGroupBy(TDataExpression.FromString(FirstFrom,GroupSQLExpression(Groups[t]))) do
         begin
           Layout:=Layouts[t];
           Name:=GroupNames[t];
           IncludeNulls:=True;
         end;
  end;

  function TryCreateSelect(const ADistinct:Boolean):TDataSelect;
  begin
    result:=TDataSelect.Create(nil);
    try
      if not CreateSelect(result,ADistinct) then
      begin
        result.Free;
        result:=nil;
      end;
    except
      on Exception do
      begin
        result.Free;  // <-- Avoid memory leak
        raise;
      end;
    end;
  end;

  procedure DoParse;
  var I:Integer;
      Distinct : Boolean;
  begin
    FError:=ErrorProc;

    Offset:=0;
    Limit:=-1;

    tmpSum:=nil;
    tmpFrom:=nil;
    tmpOwnedFrom:=nil;

    SkipDelimiters;

    Optional('select');

    SkipDelimiters;

    Distinct:=Optional('distinct');

    SkipDelimiters;

    Expressions:=GetExpressions;

    if Expressions<>nil then
    begin
      if not ParseAliases then
         Exit;

      ParseText;
      HasColumns:=False;
      ReadLayouts;
      for I:=0 to High(Expressions) do Expressions[I]:=RewriteCases(Expressions[I]);
      for I:=0 to High(Groups) do Groups[I]:=RewriteCases(Groups[I]);
      for I:=0 to High(OrderBy) do OrderBy[I]:=RewriteCases(OrderBy[I]);
      Having:=RewriteCases(Having);
      if Offset<0 then Offset:=0;

      if ParseFrom then
      begin
        try
          ExtractMeasures;
          TrySummary;
          if HasColumns then
            begin
              if tmpSum=nil then raise ESQLParser.Create('COLUMNS requires an aggregate');
              if (Formulas<>nil) or (Having<>'') then
                 raise ESQLParser.Create('COLUMNS requires plain aggregates without HAVING');
            end;
        except
          on Exception do
          begin
            // Avoid memory leak
            tmpSum.Free;
            tmpSum:=nil;

            raise;
          end;
        end;

        if tmpSum=nil then
           result:=TryCreateSelect(Distinct)
        else
        try
          result:=tmpSum;
          ParseGroups;
          tmpSum.Start:=Offset;
          tmpSum.Limit:=Limit;
          if Formulas<>nil then
          begin
            tmpSum.Calculated.ProjectOnly:=True;
            for I:=0 to High(Formulas) do
                tmpSum.Calculated.Add(OutputNames[I],Formulas[I]);
            tmpSum.Calculated.OrderBy:=OrderBy;
            if Having<>'' then tmpSum.Having.Add(Having);
          end;
        except
          on Exception do
          begin
            // Avoid memory leak
            result.Free;

            raise;
          end;
        end;
      end;
    end
    else
      DoError('Missing expression(s)');
  end;

var DataOwner : TSQLDataItemOwner;
    tmp : TDataItem;
    t : Integer;
    OldDecimal,
    OldThousands : Char;
begin
  result:=nil;

  // Numeric Expressions must use "." (dot) as decimal separator, to
  // distinguish ambigous [1,2] as an array of two integers, instead of
  // a 1.2 float number.

  OldDecimal:=FormatSettings.DecimalSeparator;
  OldThousands:=FormatSettings.ThousandSeparator;
  FormatSettings.DecimalSeparator:='.';
  FormatSettings.ThousandSeparator:=#0;
  try
    DoParse;

    if result<>nil then
    begin
      for t:=Low(tmpOwnedFrom) to High(tmpOwnedFrom) do
      begin
        DataOwner:=TSQLDataItemOwner.Create(result);
        DataOwner.Data:=tmpOwnedFrom[t];
        tmpOwnedFrom[t]:=nil;
      end;

      tmpOwnedFrom:=nil;
    end;
  finally
    for tmp in tmpOwnedFrom do
        tmp.Free;

    FormatSettings.DecimalSeparator:=OldDecimal;
    FormatSettings.ThousandSeparator:=OldThousands;
  end;
end;

function GetFilter(const AData:TDataItem; const AFilter:String):TExpression;
begin
  if AFilter='' then
     result:=nil
  else
     result:=TDataFilter.FromString(AData,AFilter);
end;

class function TBISQL.SummaryOf(const AData:TDataItem; const ASummary,AHaving,AFilter: String): TDataItem;

  procedure PrepareSummary(const Summary:TSummary; const Data:TDataItem;
                           const Items : TArray<String>);

    function CreateGroup(const S:String):TGroupBy;
    var tmp : TDataItem;
    begin
      tmp:=Data.Items.Find(S);

      if tmp=nil then
         result:=Summary.AddGroupBy(TDataExpression.FromString(Data,S),True)
      else
         result:=Summary.AddGroupBy(tmp);
    end;

  var S : TArray<String>;
      t : Integer;
      tmpS : String;
      Aggregate : TAggregate;
      tmpPart : TDateTimePart;
      tmp : TDataItem;
  begin
    // Measures
    S:=Items[0].Split([',']);

    if Length(S)=0 then
       Summary.AddMeasure(Data,TAggregate.Count)
    else
    for t:=0 to High(S) do
    begin
      tmpS:=S[t];

      if TSQLParser.FindAggregate(tmpS,Aggregate) then
      begin
        tmp:=Data.Items.Find(tmpS);

        if tmp=nil then
           Summary.AddMeasure(TDataExpression.FromString(Data,tmpS),Aggregate)
        else
           Summary.AddMeasure(tmp,Aggregate);
      end
      else
        raise EBIException.CreateFmt(BIMsg_Summary_WrongAggregate,[tmpS]);
    end;

    // GroupBy
    if Length(Items)>1 then
    begin
      S:=Items[1].Split([',']);

      for t:=0 to High(S) do
      begin
        tmpS:=S[t];

        if TSQLParser.FindGroupByPart(tmpS,tmpPart) then
           CreateGroup(tmpS).DatePart:=tmpPart
        else
           CreateGroup(tmpS);
      end;
    end;
  end;

var tmp: TSummary;
    Items : TArray<String>;
begin
  result:=nil;

  Items:=ASummary.Split([';']);

  if Length(Items)>0 then
  begin
    tmp:=TSummary.Create(nil);
    try
      if AData<>nil then
      begin
        TSummaryAccess(tmp).SetDirectFilter(GetFilter(AData,AFilter));

        if AHaving<>'' then
           tmp.Having.Add(AHaving);

        PrepareSummary(tmp,AData,Items);

        result:=tmp.Calculate;
      end;
    finally
      tmp.Free;
    end;
  end;
end;

class function TBISQL.QueryOf(const AData:TDataItem; const AQuery,AFilter,ADistinct: String): TDataItem;
var tmp : TDataSelect;
    Items : TArray<String>;
    tmpS : String;
begin
  result:=nil;

  Items:=AQuery.Split([',']);

  if Length(Items)>0 then
  begin
    tmp:=TDataSelect.Create(nil);
    try
      if AData<>nil then
      begin
        tmp.Data:=AData;

        TDataCursorAccess(tmp).SetDirectFilter(GetFilter(tmp.Data,AFilter));

        for tmpS in Items do
            tmp.Add(tmp.Data.Items.Find(tmpS));

        tmp.Distinct:=ADistinct<>'';

        result:=tmp.Calculate;
      end;
    finally
      tmp.Free;
    end;
  end;
end;

{ TBISQLFileSource }

function TBISQLSource.Import(const Strings:TStrings):TDataArray;
var SQL : TSQLParser;
begin
  SQL:=TSQLParser.Create(nil,Strings.Text);
  try
    result:=DataArrayFrom(SQL.Calculate);
  finally
    SQL.Free;
  end;
end;

function TBISQLSource.DoImportFile(const FileName: String): TDataArray;
begin
  result:=DataArrayFrom(FromText(TBITextSource.LoadFromFile(FileName)));
end;

class function TBISQLSource.FileFilter: TFileFilters;
begin
  result:=nil;
  result.Add('SQL files','*.sql');
end;

class function TBISQLSource.Supports(const Extension: String): Boolean;
begin
  result:=SameText(Extension,'.SQL');
end;

initialization
  TParameterExpression.Registered.Add(TSQLScalar);
  TParameterExpression.Registered.Add(TSQLCase);
  TParameterExpression.Registered.Add(TSQLNullTest);
  TParameterExpression.Registered.Add(TSQLLike);
  TParameterExpression.Registered.Add(TSQLInList);
  TParameterExpression.Registered.Add(TSQLBetween);
  TBIFileImporters.RegisterClass(TBISQLSource);
finalization
  TParameterExpression.Registered.Remove(TSQLScalar);
  TParameterExpression.Registered.Remove(TSQLCase);
  TParameterExpression.Registered.Remove(TSQLNullTest);
  TParameterExpression.Registered.Remove(TSQLLike);
  TParameterExpression.Registered.Remove(TSQLInList);
  TParameterExpression.Registered.Remove(TSQLBetween);
  TBIFileImporters.UnRegisterClass(TBISQLSource);
end.
