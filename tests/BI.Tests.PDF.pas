{*********************************************}
{  TeeBI Software Library                     }
{  TESTS PDF data import                      }
{  Copyright (c) 2015-2026 by Steema Software }
{  All Rights Reserved                        }
{*********************************************}
unit BI.Tests.PDF;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TPDFImport_Test=class(TObject)
  strict private
    class function FindPDF(const AFileName:String):String; static;
    class procedure AssertContains(const AFileName,AText:String; const AColumns,AColumn:Integer); static;
  public
    [Test]
    procedure ImporterRegistration;

    [Test]
    procedure PlainText;

    [Test]
    procedure Invoice;

    [Test]
    procedure Table;
  end;

implementation

uses
  System.SysUtils, System.IOUtils,
  BI.Arrays, BI.DataItem, BI.DataSource, BI.PDF;

class function TPDFImport_Test.FindPDF(const AFileName:String):String;
const Folders : Array[0..5] of String=(
        'files\pdf',
        '..\files\pdf',
        '..\..\files\pdf',
        'tests\files\pdf',
        '..\tests\files\pdf',
        '..\..\tests\files\pdf');
var Folder : String;
begin
  for Folder in Folders do
  begin
    result:=TPath.GetFullPath(TPath.Combine(Folder,AFileName));

    if TFile.Exists(result) then
       Exit;
  end;

  Assert.Fail('PDF test file cannot be found: '+AFileName);
  result:='';
end;

class procedure TPDFImport_Test.AssertContains(const AFileName,AText:String; const AColumns,AColumn:Integer);

var Data,Column : TDataItem;
    Row : TInteger;
begin
  Data:=TPDFSource.FromFile(FindPDF(AFileName));
  try
    Assert.IsNotNull(Data);
    Assert.AreEqual<Integer>(AColumns,Data.Items.Count,'Unexpected number of PDF columns');

    Column:=Data.Items[AColumn];
    for Row:=0 to Column.Count-1 do
        if Pos(UpperCase(AText),UpperCase(Column.DataToString(Row)))>0 then
           Exit;

    Assert.Fail('Text not found in the expected column of '+AFileName+': '+AText);
  finally
    Data.Free;
  end;
end;

procedure TPDFImport_Test.ImporterRegistration;
begin
  Assert.AreEqual<TClass>(TPDFSource,TBIFileImporters.GuessExtension('.pdf'));
end;

procedure TPDFImport_Test.PlainText;
begin
  AssertContains('sample-1-page.pdf','machine-generated sample file',1,0);
end;

procedure TPDFImport_Test.Invoice;
var Data : TDataItem;
    Row : TInteger;
begin
  AssertContains('sample-invoice.pdf','Batch processing',4,0);

  Data:=TPDFSource.FromFile(FindPDF('sample-invoice.pdf'));
  try
    Assert.IsTrue(Data.Items[2].Kind.IsNumeric,Data.Items[2].DataToString(0));
    Assert.IsTrue(Data.Items[3].Kind.IsNumeric,Data.Items[3].DataToString(0));
    for Row:=0 to Data.Count-1 do
    begin
      Assert.IsFalse(Data.Items[2].Missing[Row]);
      Assert.IsFalse(Data.Items[3].Missing[Row]);
      Assert.AreEqual(0.0,Data.Items[2].NumberAt(Row),1E-8);
      Assert.AreEqual(0.0,Data.Items[3].NumberAt(Row),1E-8);
    end;
  finally
    Data.Free;
  end;
end;

procedure TPDFImport_Test.Table;
var Data : TDataItem;
begin
  AssertContains('sample-table.pdf','Ballpoint pens',5,1);

  Data:=TPDFSource.FromFile(FindPDF('sample-table.pdf'));
  try
    Assert.IsTrue(Data.Items[3].Kind.IsNumeric,Data.Items[3].DataToString(0));
    Assert.IsTrue(Data.Items[4].Kind.IsNumeric,Data.Items[4].DataToString(0));
    Assert.AreEqual(285.0,Data.Items[3].NumberAt(0),1E-8);
    Assert.AreEqual(5700.0,Data.Items[4].NumberAt(0),1E-8);
  finally
    Data.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TPDFImport_Test);

end.
