{*********************************************}
{  TeeBI Software Library                     }
{  Zip Compression abstract class             }
{  Copyright (c) 2016-2026 by Steema Software }
{  All Rights Reserved                        }
{*********************************************}
unit BI.Compression;

interface

{
 TCompression implements zip / unzip compression of a TStream or *.zip file

 The TCompression.Plugin property determines which "engine" is used:

 Default: "System.Zip" Delphi RTL

 Alternative:

   mORMot SynLZ:

    uses BI.Compression, BI.Compression.SynZip;
    TCompression.Plugin:=TSynZipCompression;

   To reset back to default:

    TCompression.Plugin:=TSystemCompression;

 Notes:

   TCompression.Compress method does not alter the Stream Position, it compresses
   starting from the current position.
}

uses
  {System.}Classes,
  {$IFDEF FPC}
  BI.FPC,
  {$ELSE}
  System.Zip,
  {$ENDIF}

  BI.Arrays.Strings;

type
  TCompressionError=function(const Text:String):Boolean of object;

  TCompressionPlugin=class abstract
  public
    procedure ExtractToFolder(const AFileName, AFolder, APassword:String;
                              const AError:TCompressionError); virtual;
    function Compress(const AStream:TStream; const AName:String):TMemoryStream; virtual; abstract;
    function DeCompress(const AStream:TStream; const AName:String):TMemoryStream; overload; virtual; abstract;
    function DeCompress(const AFileName:String;
                        const APassword:String='';
                        const AError:TCompressionError=nil):TStringArray; overload; virtual; abstract;
  end;

  TCompressionPluginClass=class of TCompressionPlugin;

  TCompression=record
  private
    class var
      IPlugin : TCompressionPlugin;

    class function GetPlugin:TCompressionPluginClass; static;
    class procedure SetPlugin(const Value:TCompressionPluginClass); static;
  public
    class function Compress(const AStream:TStream; const AName:String):TMemoryStream; static; inline;
    class function DeCompress(const AStream:TStream; const AName:String):TMemoryStream; overload; static; inline;
    class function DeCompress(const AFileName:String;
                              const APassword:String='';
                              const AError:TCompressionError=nil):TStringArray; overload; static; inline;

    class procedure ExtractTar(const Path,Folder:String; const Member:String='**/*'); static;
    class procedure ExtractGZip(const Path,Target:String); static;
    class procedure ExtractToFolder(const AFileName, AFolder:String;
                                    const APassword:String='';
                                    const AError:TCompressionError=nil); static;

    class property Plugin : TCompressionPluginClass read GetPlugin write SetPlugin;
  end;

{$IFNDEF FPC}
{$IF CompilerVersion>=31}
{$DEFINE ENCRYPTEDZIP}
{$ENDIF}
{$ENDIF}

type
  TSystemCompression=class(TCompressionPlugin)
  private
    function ExtractFiles(const AFileName, AFolder, APassword:String;
                          const AError:TCompressionError;
                          const CreateSubDirs:Boolean):TStringArray;
  {$IFDEF ENCRYPTEDZIP}
    function DecryptZipStream(const InStream: TStream;
                              const ZipFile: TZipFile;
                              const Item: TZipHeader;
                              IsEncrypted: Boolean): TStream;
  {$ENDIF}

  public
    procedure ExtractToFolder(const AFileName, AFolder, APassword:String;
                              const AError:TCompressionError); override;
    function Compress(const AStream:TStream; const AName:String):TMemoryStream; override;
    function DeCompress(const AStream:TStream; const AName:String):TMemoryStream; override;

    function DeCompress(const AFileName:String;
                        const APassword:String='';
                        const AError:TCompressionError=nil):TStringArray; override;
  end;

implementation

uses
  {System.}SysUtils,

  {$IFNDEF FPC}
  System.IOUtils, System.ZLib, System.Masks,
  {$ELSE}
  zstream,
  {$ENDIF}

  BI.Languages.English, BI.UI, BI.Arrays;

procedure TCompressionPlugin.ExtractToFolder(const AFileName, AFolder, APassword:String;
                                             const AError:TCompressionError);
var Zip : TSystemCompression;
begin
  Zip:=TSystemCompression.Create;
  try
    Zip.ExtractToFolder(AFileName,AFolder,APassword,AError);
  finally
    Zip.Free;
  end;
end;

{ TSystemCompression }

{$IFDEF ENCRYPTEDZIP}
function TSystemCompression.DecryptZipStream(const InStream: TStream;
                                             const ZipFile: TZipFile;
                                             const Item: TZipHeader;
                                             IsEncrypted: Boolean): TStream;
begin
  if IsEncrypted then
     result:=TCrypto.Decrypt(InStream) // <-- Pending !
  else
     result:=InStream;
end;
{$ENDIF}

function TSystemCompression.Compress(const AStream:TStream; const AName:String):TMemoryStream;
var Z : TZipFile;
begin
  Z:=TZipFile.Create;
  try
    result:=TMemoryStream.Create;
    Z.Open(result,TZipMode.zmWrite);
    Z.Add(AStream,AName);
    Z.Close;
  finally
    Z.Free;
  end;
end;

function TSystemCompression.DeCompress(const AStream:TStream; const AName:String):TMemoryStream;

  procedure DoError; {$IFNDEF FPC}{$IF CompilerVersion>=37}noreturn;{$ENDIF}{$ENDIF}
  begin
    raise EBIException.Create(BIMsg_Web_ErrorUnzip);
  end;

var zip : TZipFile;
    tmpOut : TBytes;
begin
  {$IFDEF FPC}
  result:=nil;
  {$ENDIF}

  zip:=TZipFile.Create;
  try
    zip.Open(AStream,TZipMode.zmRead);
    zip.Read(AName,tmpOut);

    if Length(tmpOut)=0 then
       DoError;

    result:=TBytesStream.Create(tmpOut);
  finally
    zip.Free;
  end;
end;

function TSystemCompression.DeCompress(const AFileName:String;
                                       const APassword:String;
                                       const AError:TCompressionError):TArrayOfStrings{TStringArray};
begin
  result:=ExtractFiles(AFileName,TPath.GetTempPath,APassword,AError,False);
end;

procedure TSystemCompression.ExtractToFolder(const AFileName, AFolder, APassword:String;
                                             const AError:TCompressionError);
begin
  ExtractFiles(AFileName,AFolder,APassword,AError,True);
end;

function TSystemCompression.ExtractFiles(const AFileName, AFolder, APassword:String;
                                         const AError:TCompressionError;
                                         const CreateSubDirs:Boolean):TArrayOfStrings;

  procedure DoError;
  var tmp : String;
  begin
    tmp:=Format(BIMsg_ZIP_FileNotValid,[AFileName]);

    if (not Assigned(AError)) or (not AError(tmp)) then
       raise EBIException.Create(tmp);
  end;

var Zip : TZipFile;
    Entry : String;
    t : Integer;
begin
  result:=nil;

  if not TZipFile.IsValid(AFileName) then
  begin
    DoError;
    Exit;
  end;

  Zip:=TZipFile.Create;
  try
    {$IFDEF ENCRYPTEDZIP}
    if APassword<>'' then
       Zip.OnCreateDecompressStream:=DecryptZipStream;
    {$ENDIF}

    Zip.Open(AFileName,zmRead);
    try
      for t:=0 to Zip.FileCount-1 do
      begin
        Entry:=StringReplace(Zip.FileName[t],'\','/',[rfReplaceAll]);
        if CreateSubDirs and
           ((Entry='') or (Copy(Entry,1,1)='/') or (Pos(':',Entry)>0) or
            (Pos('/../','/'+Entry+'/')>0)) then
           raise EBIException.Create('Invalid ZIP entry path: '+Entry);

        Zip.Extract(t,AFolder,CreateSubDirs);

        if not CreateSubDirs then
           result.Add(TPath.Combine(AFolder,Copy(Entry,LastDelimiter('/',Entry)+1,Length(Entry))));
      end;
    finally
      Zip.Close;
    end;
  finally
    Zip.Free;
  end;
end;

{ TCompression }

class function TCompression.Compress(const AStream: TStream; const AName:String): TMemoryStream;
begin
  result:=IPlugin.Compress(AStream,AName);
end;

class function TCompression.DeCompress(const AStream:TStream; const AName:String):TMemoryStream;
begin
  result:=IPlugin.DeCompress(AStream,AName);
end;

class function TCompression.GetPlugin: TCompressionPluginClass;
begin
  if IPlugin=nil then
     result:=nil
  else
     result:=TCompressionPluginClass(IPlugin.ClassType);
end;

class procedure TCompression.SetPlugin(const Value: TCompressionPluginClass);
begin
  IPlugin.Free;
  IPlugin:=Value.Create;
end;

class function TCompression.DeCompress(const AFileName:String;
                                       const APassword:String='';
                                       const AError:TCompressionError=nil):TArrayOfStrings{TStringArray};
begin
  result:=IPlugin.DeCompress(AFileName,APassword,AError);
end;

// Read POSIX USTAR into a fresh private directory. Never materialize links.
class procedure TCompression.ExtractTar(const Path,Folder:String; const Member:String);
var Header:array[0..511] of Byte;

  function Field(Start,Count:Integer):String;
  var I:Integer;
  begin
    Result:='';
    for I:=Start to Start+Count-1 do
    begin
      if Header[I]=0 then Break;
      Result:=Result+Char(Header[I]);
    end;
  end;

  function Octal(Start,Count:Integer):Int64;
  var C:Char;
      S:String;
  begin
    S:=Trim(Field(Start,Count));
    if S='' then raise EStreamError.Create('Missing TAR number');
    Result:=0;
    for C in S do
    begin
      if not CharInSet(C,['0'..'7']) then raise EStreamError.Create('Invalid TAR number');
      Result:=Result*8+Ord(C)-48;
    end;
  end;

var Input,Output:TFileStream;
    Name,Prefix,Target,Pattern,Base:String;
    Mask:TMask;
    Size,Next:Int64;
    I,Sum:Integer;
    Recursive:Boolean;
begin
  Pattern:=StringReplace(Member,'/',PathDelim,[rfReplaceAll]);
  Base:=ExtractFilePath(Pattern);
  Recursive:=ExtractFileName(ExcludeTrailingPathDelimiter(Base))='**';
  if Recursive then Base:=ExtractFilePath(ExcludeTrailingPathDelimiter(Base));
  Pattern:=ExtractFileName(Pattern);
  if Pattern='' then Pattern:='*';
  Mask:=TMask.Create(Pattern);
  try
    Input:=TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite);
    try
      while True do
      begin
        Input.ReadBuffer(Header,512);
        Sum:=0;
        for I:=0 to 511 do Inc(Sum,Header[I]);
        if Sum=0 then
        begin
          Input.ReadBuffer(Header,512);
          for I:=0 to 511 do
            if Header[I]<>0 then raise EStreamError.Create('Invalid TAR terminator');
          Break;
        end;
        for I:=148 to 155 do Inc(Sum,32-Integer(Header[I]));
        if (Sum<>Octal(148,8)) or (Field(257,6)<>'ustar') then
           raise EStreamError.Create('Invalid or unsupported USTAR header');
        if not (Header[156] in [0,48,53]) then
           raise EStreamError.Create('Unsupported TAR entry type');
        Name:=Field(0,100);
        Prefix:=Field(345,155);
        if Prefix<>'' then Name:=Prefix+'/'+Name;
        while Copy(Name,1,2)='./' do Delete(Name,1,2);
        Size:=Octal(124,12);
        Next:=Input.Position+((Size+511) div 512)*512;
        if Next>Input.Size then raise EStreamError.Create('Truncated TAR entry');
        if Header[156]<>53 then
        begin
          if (Name='') or (Name[1]='/') or (Name[Length(Name)]='/') or (Pos('\',Name)>0) or (Pos(':',Name)>0) or
             (Pos('./',Name+'/')>0) or (Pos(' /',Name+'/')>0) or (Pos('//',Name)>0) then
             raise EStreamError.Create('Invalid TAR path');
          Name:=StringReplace(Name,'/',PathDelim,[rfReplaceAll]);
          if ((Recursive and SameText(Copy(Name,1,Length(Base)),Base)) or
              SameText(ExtractFilePath(Name),Base)) and Mask.Matches(ExtractFileName(Name)) then
          begin
            Target:=IncludeTrailingPathDelimiter(Folder)+Name;
            if FileExists(Target) then raise EStreamError.Create('Duplicate TAR entry');
            ForceDirectories(ExtractFileDir(Target));
            Output:=TFileStream.Create(Target,fmCreate);
            try
              if Size>0 then Output.CopyFrom(Input,Size);
            finally
              Output.Free;
            end;
          end;
        end;
        Input.Position:=Next;
      end;
    finally
      Input.Free;
    end;
  finally
    Mask.Free;
  end;
end;

class procedure TCompression.ExtractGZip(const Path,Target:String);
var Input,Output:TFileStream;
    Stream:TStream;
    Buffer:array[0..16383] of Byte;
    N:Integer;
    Expected:Cardinal;
begin
  Input:=TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite);
  try
    Input.ReadBuffer(Buffer,3);
    if (Input.Size<18) or (Buffer[0]<>$1F) or (Buffer[1]<>$8B) or (Buffer[2]<>8) then
       raise EStreamError.Create('Invalid GZIP header');
    Input.Position:=Input.Size-4;
    Input.ReadBuffer(Expected,4);
    Input.Position:=0;
    {$IFDEF FPC}
    Stream:=TGZFileStream.Create(Path,gzOpenRead);
    {$ELSE}
    Stream:=TZDecompressionStream.Create(Input,31);
    {$ENDIF}
    try
      Output:=TFileStream.Create(Target,fmCreate);
      try
        repeat
          N:=Stream.Read(Buffer,SizeOf(Buffer));
          if N<0 then raise EStreamError.Create('Invalid GZIP data');
          if N>0 then Output.WriteBuffer(Buffer,N);
        until N=0;
        if Cardinal(Output.Size)<>Expected then raise EStreamError.Create('Invalid GZIP size');
      finally
        Output.Free;
      end;
    finally
      Stream.Free;
    end;
  finally
    Input.Free;
  end;
end;

class procedure TCompression.ExtractToFolder(const AFileName, AFolder, APassword:String;
                                              const AError:TCompressionError);
begin
  IPlugin.ExtractToFolder(AFileName,AFolder,APassword,AError);
end;

{$IFNDEF FPC}
initialization
  TCompression.Plugin:=TSystemCompression;
finalization
  TCompression.IPlugin.Free;
{$ENDIF}
end.
