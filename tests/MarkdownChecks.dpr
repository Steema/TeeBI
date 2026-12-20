program MarkdownChecks;
{$APPTYPE CONSOLE}
uses System.Classes, System.SysUtils, System.IOUtils, BI.Arrays, BI.DataItem, BI.Markdown;
var M : TBIMarkdown;
    L : TStringList;
    FileName : String;
    A,B : TDataArray;
begin
  M:=TBIMarkdown.Create;
  L:=TStringList.Create;
  try
    L.Add('~~~');
    L.Add('a|b');
    L.Add('-|-');
    L.Add('~~~');
    L.Add('Name | Value');
    L.Add(':---|---:');
    L.Add('| A\|B, "C" | 42 |');
    L.Add('| | 75 |');
    L.Add('| a<br>b | |');
    L.Add('');
    L.Add('| Test |');
    L.Add('| --- |');
    L.Add('| abc |');
    A:=M.Import(L);
    try
      Assert(Length(A)=2);
      Assert(A[1].Items[0].TextData[0]='abc');
      FileName:=TPath.Combine(TPath.GetTempPath,TPath.GetRandomFileName+'.md');
      try
        TBIMarkdownExport.SaveToFile(A[0],FileName);
        B:=M.ImportFile(FileName);
      finally
        DeleteFile(FileName);
      end;
      try
        Assert(B[0].Count=3);
        Assert(B[0].Items[0].TextData[0]='A|B, "C"');
        Assert(B[0].Items[1].Int32Data[0]=42);
        Assert(B[0].Items[0].Missing[1]);
        Assert(B[0].Items[1].Missing[2]);
        Assert(B[0].Items[0].TextData[2]='a'+sLineBreak+'b');
      finally
        B.FreeAll;
      end;
    finally
      A.FreeAll;
    end;
  finally
    L.Free;
    M.Free;
  end;
  WriteLn('OK');
end.
