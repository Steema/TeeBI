{*********************************************}
{  TeeBI Software Library                     }
{  Markdown table import and export           }
{  Copyright (c) 2015-2026 by Steema Software }
{  All Rights Reserved                        }
{*********************************************}
unit BI.Markdown;

interface

uses
  {System.}Classes, BI.DataItem, BI.DataSource, BI.Arrays;

type
  TBIMarkdown=class(TBITextSource)
  public
    class function FileFilter:TFileFilters; override;
    class function Supports(const Extension:String):Boolean; override;
    function Import(const Strings:TStrings):TDataArray; override;
  end;

  TBIMarkdownExport=class(TBITextExport)
  private
    Lines : TStrings;
    procedure AddRow(const AIndex:TInteger);
  protected
    procedure DoEmit(const AItems:TStrings); override;
  public
    class function FileFilter:TFileFilters; override;
    class function Supports(const Extension:String):Boolean; override;
  end;

implementation

uses
  {System.}SysUtils, BI.CSV;

class function TBIMarkdown.FileFilter:TFileFilters;
begin
  result:=nil;
  result.Add('Markdown files','*.md');
end;

class function TBIMarkdown.Supports(const Extension:String):Boolean;
begin
  result:=SameText(Extension,'.md');
end;

class function TBIMarkdownExport.FileFilter:TFileFilters;
begin
  result:=TBIMarkdown.FileFilter;
end;

class function TBIMarkdownExport.Supports(const Extension:String):Boolean;
begin
  result:=TBIMarkdown.Supports(Extension);
end;

function Replace(const S,OldText,NewText:String):String;
begin
  result:=StringReplace(S,OldText,NewText,[rfReplaceAll]);
end;

function Decode(const S:String):String;
begin
  result:=Replace(Trim(S),'<br>',sLineBreak);
  result:=Replace(result,'&lt;','<');
  result:=Replace(result,'&gt;','>');
  result:=Replace(result,'&amp;','&');
end;

function SplitRow(const S:String; const Cells:TStrings):Boolean;
var I,Start : Integer;
    Value : String;
begin
  Cells.Clear;
  result:=False;
  I:=1;
  Start:=1;
  Value:='';

  while I<=Length(S) do
  begin
    if (S[I]='\') and (I<Length(S)) and ((S[I+1]='|') or (S[I+1]='\')) then
    begin
      Value:=Value+Copy(S,Start,I-Start)+S[I+1];
      Inc(I);
      Start:=I+1;
    end
    else
    if S[I]='|' then
    begin
      result:=True;
      if I>1 then
         Cells.Add(Decode(Value+Copy(S,Start,I-Start)));
      Value:='';
      Start:=I+1;
    end;

    Inc(I);
  end;

  if (Start<=Length(S)) or (Value<>'') then
     Cells.Add(Decode(Value+Copy(S,Start,MaxInt)));

  result:=result and (Cells.Count>0);
end;

function IsSeparator(const Cells:TStrings):Boolean;
var S : String;
    I,L : Integer;
begin
  for S in Cells do
  begin
    I:=1;
    L:=Length(S);
    if (L>0) and (S[1]=':') then Inc(I);
    if (L>0) and (S[L]=':') then Dec(L);
    if I>L then Exit(False);
    while I<=L do
    begin
      if S[I]<>'-' then Exit(False);
      Inc(I);
    end;
  end;
  result:=True;
end;

function TBIMarkdown.Import(const Strings:TStrings):TDataArray;
var Cells,Rows : TStringList;
    CSV : TBICSV;
    I,N,Width : Integer;
    S,Fence : String;
    Tables : TDataArray;

  procedure AddLine;
  var J : Integer;
      Line : String;
  begin
    Line:='';
    for J:=0 to Width-1 do
    begin
      if J>0 then Line:=Line+CSV.Delimiter;
      if (J<Cells.Count) and (Cells[J]<>'') then
         Line:=Line+Cells[J]
      else
         Line:=Line+CSV.MissingValue;
    end;
    Rows.Add(Line);
  end;

begin
  result:=nil;
  if Strings=nil then Exit;

  Cells:=TStringList.Create;
  Rows:=TStringList.Create;
  try
    try
      I:=0;
      Fence:='';
      while I<Strings.Count-1 do
      begin
        S:=Trim(Strings[I]);
        Inc(I);
        if Fence<>'' then
        begin
          if (Pos(Fence,S)=1) and (Replace(S,Fence[1],'')='') then
             Fence:='';
          Continue;
        end;

        if (Copy(S,1,3)='~~~') or (Copy(S,1,3)='```') then
        begin
          N:=3;
          while (N<Length(S)) and (S[N+1]=S[1]) do Inc(N);
          Fence:=Copy(S,1,N);
          Continue;
        end;

        if not SplitRow(Trim(Strings[I]),Cells) or not IsSeparator(Cells) then
           Continue;
        Width:=Cells.Count;
        if not SplitRow(S,Cells) or (Cells.Count<>Width) then Continue;

        Inc(I);
        Rows.Clear;
        CSV:=TBICSV.Create;
        try
          // Internal separators keep commas, tabs and literal quotes intact.
          CSV.Delimiter:=#31;
          CSV.Quote:=#$E000;
          CSV.Header.Headers:=TTextHeaders.Yes;
          CSV.MissingValue:=MissingValue;
          if CSV.MissingValue='' then CSV.MissingValue:=#$E001;
          CSV.ZeroOneAsBoolean:=ZeroOneAsBoolean;
          AddLine;
          while (I<Strings.Count) and SplitRow(Trim(Strings[I]),Cells) do
          begin
            AddLine;
            Inc(I);
          end;

          Tables:=CSV.Import(Rows);
          result.Add(Tables);
          result[High(result)].Name:='Table'+IntToStr(Length(result));
        finally
          CSV.Free;
        end;
      end;
    except
      result.FreeAll;
      raise;
    end;
  finally
    Rows.Free;
    Cells.Free;
  end;
end;

function Encode(const S:String):String;
begin
  result:=Replace(S,'&','&amp;');
  result:=Replace(result,'<','&lt;');
  result:=Replace(result,'>','&gt;');
  result:=Replace(result,'\','\\');
  result:=Replace(result,'|','\|');
  result:=Replace(result,#13#10,#10);
  result:=Replace(result,#13,#10);
  result:=Replace(result,#10,'<br>');
end;

procedure TBIMarkdownExport.AddRow(const AIndex:TInteger);
var Col : TDataItem;
    Line : String;
begin
  Line:='|';
  for Col in Items do
  begin
    Line:=Line+' ';
    if not Col.Missing[AIndex] then
       Line:=Line+Encode(DataToString(Col,AIndex));
    Line:=Line+' |';
  end;
  Lines.Add(Line);
end;

procedure TBIMarkdownExport.DoEmit(const AItems:TStrings);
var Col : TDataItem;
    Header,Separator : String;
begin
  if Length(Items)=0 then Exit;
  Header:='|';
  Separator:='|';
  for Col in Items do
  begin
    Header:=Header+' '+Encode(Col.Name)+' |';
    Separator:=Separator+' --- |';
  end;
  AItems.Add(Header);
  AItems.Add(Separator);
  if not SchemaOnly then
  begin
    Lines:=AItems;
    try
      Cursor.Loop(AddRow);
    finally
      Lines:=nil;
    end;
  end;
end;

initialization
  TBIFileImporters.RegisterClass(TBIMarkdown);
  TBIExporters.RegisterClass(TBIMarkdownExport);
finalization
  TBIExporters.UnRegisterClass(TBIMarkdownExport);
  TBIFileImporters.UnRegisterClass(TBIMarkdown);
end.
