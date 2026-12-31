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
  System.IOUtils,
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
