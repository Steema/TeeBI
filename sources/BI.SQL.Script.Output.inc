type
  TScriptOutput=class
  private
    Builder:TStringBuilder;
    Writer:TBIExport;
    Binary:TMemoryStream;
    Content:String;
    Seen,Workbook:Boolean;
    procedure Append(const Data:TDataItem);
  public
    constructor Create(const Ext:String; const ToFile:Boolean);
    destructor Destroy; override;
    function Collect(const Script:TSQLScript; const Text:String):String;
  end;

constructor TScriptOutput.Create(const Ext:String; const ToFile:Boolean);
var Kind:TBIExportClass;
begin
  inherited Create;
  if not ToFile and SameText(Ext,'.json') then
  begin
    Builder:=TStringBuilder.Create;
    Builder.Append('[');
  end
  {$IFNDEF FPC}
  else if ToFile and SameText(Ext,'.xlsx') then
  begin
    Workbook:=True;
    Binary:=TMemoryStream.Create;
  end
  {$ENDIF}
  else if ToFile and SameText(Ext,TDataItemPersistence.Extension) then
    Binary:=TMemoryStream.Create
  else
  begin
    Kind:=TBIExporters.GuessExtension(Ext);
    if not ((Kind=TBICSVExport) or (Kind=TBIJSONExport) or
            (Kind=TBIXMLExport) {$IFNDEF TEEBI_HEADLESS}or (Kind=TBIHTMLExport){$ENDIF} or (Kind=TBIMarkdownExport)) then
       raise ESQLParser.Create('Unsupported output format: '+Ext);
    Writer:=Kind.Create;
    if (Kind=TBICSVExport) and SameText(Ext,'.tsv') then TBICSVExport(Writer).Delimiter:=#9;
    if Kind=TBIXMLExport then TBIXMLExport(Writer).PlainValues:=True;
    {$IFNDEF TEEBI_HEADLESS}
    if Kind=TBIHTMLExport then
    begin
      TBIHTMLExport(Writer).Plain:=True;
      TBIHTMLExport(Writer).EscapeText:=True;
    end;
    {$ENDIF}
  end;
end;

destructor TScriptOutput.Destroy;
begin
  Writer.Free;
  Builder.Free;
  Binary.Free;
  inherited;
end;

procedure TScriptOutput.Append(const Data:TDataItem);
begin
  if Builder<>nil then
  begin
    if Seen then Builder.Append(',');
    TBIJSONExport.AppendTable(Builder,Data);
  end
  else if Seen then raise ESQLParser.Create('Expected one result set')
  {$IFNDEF FPC}
  else if Workbook then TBIXLSXEngine.SaveToStream(Data,Binary)
  {$ENDIF}
  else if Binary<>nil then TDataItemPersistence.Save(Data,Binary)
  else
  begin
    Writer.Data:=Data;
    try
      Content:=Writer.AsString;
    finally
      FreeAndNil(Writer);
    end;
  end;
  Seen:=True;
end;

function TScriptOutput.Collect(const Script:TSQLScript; const Text:String):String;
begin
  Script.Run(Text,Append);
  if Builder<>nil then Result:=Builder.Append(']').ToString
  else if not Seen then raise ESQLParser.Create('Expected one result set')
  else Result:=Content;
end;

function TSQLScript.QueryJSON(const Text:String):String;
begin
  Result:=QueryText(Text,'json');
end;

function TSQLScript.QueryText(const Text,FormatName:String):String;
var Output:TScriptOutput;
    Ext:String;
begin
  Ext:=Trim(FormatName);
  if Copy(Ext,1,1)<>'.' then Ext:='.'+Ext;
  Output:=TScriptOutput.Create(Ext,False);
  try
    Result:=Output.Collect(Self,Text);
  finally
    Output.Free;
  end;
end;

procedure TSQLScript.ExportFile(const Text,FileName:String);
var Output:TScriptOutput;
    Content:String;
begin
  Output:=TScriptOutput.Create(ExtractFileExt(FileName),True);
  try
    // Validate the entire script before replacing an existing file.
    Content:=Output.Collect(Self,Text);
    if Output.Binary<>nil then Output.Binary.SaveToFile(FileName)
    else
      {$IFDEF FPC}
      TBITextExport.SaveToFile(Content,FileName);
      {$ELSE}
      TFile.WriteAllText(FileName,Content,TEncoding.UTF8);
      {$ENDIF}
  finally
    Output.Free;
  end;
end;
