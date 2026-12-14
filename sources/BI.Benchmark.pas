unit BI.Benchmark;

interface

uses
  System.Diagnostics, System.Generics.Collections;

type
  TBenchmarkEntry=record
    Name : String;
    Milliseconds : Int64;
  end;

  TBenchmarkSession=class
  private
    FEntries : TList<TBenchmarkEntry>;
    FRunning : TDictionary<String,TStopwatch>;
    FRunner : String;
    FCompleteSuite : Boolean;

    class function BenchmarkFolder:String; static;
    class function SafeName(const S:String):String; static;
    function FindPrevious(const AFolder:String;
                          const AValues:TDictionary<String,Int64>):String;
  public
    Constructor Create(const ARunner:String);
    Destructor Destroy; override;

    procedure StartTest(const AName:String);
    procedure FinishTest(const AName:String);
    procedure SetTestCounts(const ATotal,AActive:Cardinal);

    // Returns the generated filename, or an empty string when tests failed.
    function SaveIfPassed(const AllPassed:Boolean):String;
  end;

implementation

uses
  System.Classes, System.IOUtils, System.SysUtils;

const
  BenchmarkVersion='TeeBI benchmark v1';
  RegressionPercent=20;
  RegressionMilliseconds=10;

{ TBenchmarkSession }

Constructor TBenchmarkSession.Create(const ARunner: String);
begin
  inherited Create;
  FRunner:=ARunner;
  FCompleteSuite:=True;
  FEntries:=TList<TBenchmarkEntry>.Create;
  FRunning:=TDictionary<String,TStopwatch>.Create;
end;

Destructor TBenchmarkSession.Destroy;
begin
  FRunning.Free;
  FEntries.Free;
  inherited;
end;

class function TBenchmarkSession.BenchmarkFolder: String;
var Folder,
    Parent : String;
begin
  Folder:=TPath.GetDirectoryName(ParamStr(0));

  repeat
    if TDirectory.Exists(TPath.Combine(Folder,'tests')) and
       TDirectory.Exists(TPath.Combine(Folder,'sources')) then
    begin
      result:=TPath.Combine(TPath.Combine(Folder,'tests'),'benchmarks');
      Exit;
    end;

    Parent:=TPath.GetDirectoryName(Folder);

    if (Parent='') or SameText(Parent,Folder) then
      break;

    Folder:=Parent;
  until False;

  result:=TPath.Combine(GetCurrentDir,'benchmarks');
end;

procedure TBenchmarkSession.FinishTest(const AName: String);
var Entry : TBenchmarkEntry;
    Name : String;
    Watch : TStopwatch;
begin
  Name:=SafeName(AName);

  if FRunning.TryGetValue(Name,Watch) then
  begin
    Watch.Stop;
    FRunning.Remove(Name);

    Entry.Name:=Name;
    Entry.Milliseconds:=Watch.ElapsedMilliseconds;
    FEntries.Add(Entry);
  end;
end;

function TBenchmarkSession.FindPrevious(const AFolder: String;
                                        const AValues:TDictionary<String,Int64>): String;
var Columns,
    Files,
    Lines : TArray<String>;
    FileName,
    Line,
    Runner : String;
    Index : Integer;
    Modified,
    Newest : TDateTime;
    Value : Int64;
begin
  result:='';
  Newest:=0;

  if not TDirectory.Exists(AFolder) then
    Exit;

  Files:=TDirectory.GetFiles(AFolder,'*-bench.txt');

  for FileName in Files do
  begin
    Lines:=TFile.ReadAllLines(FileName);
    Runner:='';

    for Line in Lines do
        if Line.StartsWith('# Runner: ') then
        begin
          Runner:=Copy(Line,11,MaxInt);
          break;
        end;

    if SameText(Runner,FRunner) then
    begin
      Modified:=TFile.GetLastWriteTime(FileName);

      if Modified>Newest then
      begin
        Newest:=Modified;
        result:=FileName;
      end;
    end;
  end;

  if result<>'' then
  begin
    Lines:=TFile.ReadAllLines(result);

    for Index:=0 to High(Lines) do
    begin
      Line:=Lines[Index];

      if (Line='') or (Line[1]='#') or Line.StartsWith('Test'#9) then
        Continue;

      Columns:=Line.Split([#9]);

      if (Length(Columns)>=2) and TryStrToInt64(Columns[1],Value) then
         AValues.AddOrSetValue(Columns[0],Value);
    end;
  end;
end;

class function TBenchmarkSession.SafeName(const S: String): String;
begin
  result:=StringReplace(S,#9,' ',[rfReplaceAll]);
  result:=StringReplace(result,#13,' ',[rfReplaceAll]);
  result:=StringReplace(result,#10,' ',[rfReplaceAll]);
end;

function TBenchmarkSession.SaveIfPassed(const AllPassed: Boolean): String;
var Current,
    Previous : Int64;
    Delta : Int64;
    Entry : TBenchmarkEntry;
    FileName,
    Folder,
    PreviousFile,
    Status : String;
    Lines : TStringList;
    PreviousValues : TDictionary<String,Int64>;
    Percent : Double;
    Regressions : Integer;
begin
  result:='';

  if not AllPassed or not FCompleteSuite then
    Exit;

  Folder:=BenchmarkFolder;
  TDirectory.CreateDirectory(Folder);

  PreviousValues:=TDictionary<String,Int64>.Create;
  Lines:=TStringList.Create;
  try
    PreviousFile:=FindPrevious(Folder,PreviousValues);
    Regressions:=0;

    Lines.Add('# '+BenchmarkVersion);
    Lines.Add('# Generated: '+FormatDateTime('yyyy-mm-dd hh:nn:ss',Now));
    Lines.Add('# Runner: '+FRunner);

    if PreviousFile='' then
       Lines.Add('# Previous: none')
    else
       Lines.Add('# Previous: '+ExtractFileName(PreviousFile));

    Lines.Add('Test'#9'Milliseconds'#9'Previous'#9'Delta'#9'Percent'#9'Status');

    for Entry in FEntries do
    begin
      Current:=Entry.Milliseconds;

      if PreviousValues.TryGetValue(Entry.Name,Previous) then
      begin
        Delta:=Current-Previous;

        if Previous=0 then
           Percent:=0
        else
           Percent:=100*Delta/Previous;

        if (Delta>=RegressionMilliseconds) and
           ((Previous=0) or (Percent>=RegressionPercent)) then
        begin
          Status:='REGRESSION';
          Inc(Regressions);
        end
        else
        if Delta>0 then
           Status:='slower'
        else
        if Delta<0 then
           Status:='faster'
        else
           Status:='same';

        Lines.Add(Entry.Name+#9+IntToStr(Current)+#9+IntToStr(Previous)+#9+
          IntToStr(Delta)+#9+FormatFloat('0.0',Percent,TFormatSettings.Invariant)+#9+Status);
      end
      else
        Lines.Add(Entry.Name+#9+IntToStr(Current)+#9+#9+#9+#9+'new');
    end;

    Lines.Insert(4,'# Regressions: '+IntToStr(Regressions));

    FileName:=FormatDateTime('yyyy-mm-dd-hh-nn-ss',Now)+'-bench.txt';
    result:=TPath.Combine(Folder,FileName);

    while TFile.Exists(result) do
    begin
      Sleep(1000);
      FileName:=FormatDateTime('yyyy-mm-dd-hh-nn-ss',Now)+'-bench.txt';
      result:=TPath.Combine(Folder,FileName);
    end;

    Lines.SaveToFile(result,TEncoding.UTF8);
  finally
    Lines.Free;
    PreviousValues.Free;
  end;
end;

procedure TBenchmarkSession.StartTest(const AName: String);
var Name : String;
begin
  Name:=SafeName(AName);
  FRunning.AddOrSetValue(Name,TStopwatch.StartNew);
end;

procedure TBenchmarkSession.SetTestCounts(const ATotal, AActive: Cardinal);
begin
  FCompleteSuite:=ATotal=AActive;
end;

end.


