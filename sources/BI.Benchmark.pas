unit BI.Benchmark;

interface

uses
  System.Diagnostics, System.Generics.Collections, System.SysUtils;

const
  BenchmarkRepetitions=3; // Keep odd for an integer median.

type
  TBenchmarkEntry=record
    Name : String;
    Samples : TArray<Int64>;
  end;

  TBenchmarkSession=class
  private
    FEntries : TList<TBenchmarkEntry>;
    FIndexes : TDictionary<String,Integer>;
    FRound : Integer;
    FFileName : String;
    FRunning : TDictionary<String,TStopwatch>;
    FRunner : String;
    FCompleteSuite : Boolean;
    function SaveMedian:String;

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

    function Run(const Suite:TFunc<Boolean>):Boolean;
    property ResultFile:String read FFileName;
  end;

procedure ConfigureSampleStore;

implementation

uses
  System.Classes, System.IOUtils, BI.Persist;

const
  BenchmarkVersion='TeeBI benchmark v1';
  RegressionPercent=20;
  RegressionMilliseconds=10;

var SampleIni : String;

procedure ConfigureSampleStore;

  function FindSamples(Folder:String):String;
  var Parent : String;
  begin
    while Folder<>'' do
    begin
      result:=TPath.Combine(Folder,'sampledata');
      if TFile.Exists(TPath.Combine(result,'SQLite_Demo.bi')) then
         Exit;
      Parent:=TPath.GetDirectoryName(Folder);
      if SameText(Parent,Folder) then
         Break;
      Folder:=Parent;
    end;
    result:='';
  end;

var Folder : String;
begin
  if SampleIni<>'' then
     Exit;
  Folder:=FindSamples(ExtractFileDir(ParamStr(0)));
  if Folder='' then
     Folder:=FindSamples(GetCurrentDir);
  if Folder='' then
     raise Exception.Create('Cannot locate sampledata/SQLite_Demo.bi');

  SampleIni:=TPath.GetTempFileName;
  TBIRegistry.UseRegistry:=False;
  TBIRegistry.IniFile:=SampleIni;
  TStores.Add('BISamples',Folder);
  TStore.DefaultName:='BISamples';
end;

{ TBenchmarkSession }

Constructor TBenchmarkSession.Create(const ARunner: String);
begin
  inherited Create;
  FRunner:=ARunner;
  FCompleteSuite:=True;
  FEntries:=TList<TBenchmarkEntry>.Create;
  FIndexes:=TDictionary<String,Integer>.Create;
  FRunning:=TDictionary<String,TStopwatch>.Create;
end;

Destructor TBenchmarkSession.Destroy;
begin
  FRunning.Free;
  FIndexes.Free;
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
    Index : Integer;
    Name : String;
    Watch : TStopwatch;
begin
  Name:=SafeName(AName);

  if FRunning.TryGetValue(Name,Watch) then
  begin
    Watch.Stop;
    FRunning.Remove(Name);

    if not FIndexes.TryGetValue(Name,Index) then
    begin
      Entry.Name:=Name;
      Index:=FEntries.Add(Entry);
      FIndexes.Add(Name,Index);
    end;
    Entry:=FEntries[Index];
    if Length(Entry.Samples)<>FRound-1 then
       raise Exception.Create('Duplicate or missing benchmark: '+Name);
    SetLength(Entry.Samples,FRound);
    Entry.Samples[FRound-1]:=Watch.ElapsedMilliseconds;
    FEntries[Index]:=Entry;
  end
  else
    raise Exception.Create('Benchmark not started: '+Name);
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

function TBenchmarkSession.Run(const Suite:TFunc<Boolean>):Boolean;
var Entry : TBenchmarkEntry;
begin
  FFileName:='';
  FEntries.Clear;
  FIndexes.Clear;
  FRunning.Clear;
  FCompleteSuite:=True;
  FRound:=0;
  repeat
    Inc(FRound);
    result:=Suite();
    if not result or not FCompleteSuite then
       Exit;
    if (FRunning.Count<>0) or (FEntries.Count=0) then
       raise Exception.Create('Incomplete benchmark suite');
    for Entry in FEntries do
        if Length(Entry.Samples)<>FRound then
           raise Exception.Create('Missing benchmark: '+Entry.Name);
  until FRound=BenchmarkRepetitions;
  FFileName:=SaveMedian;
end;

function TBenchmarkSession.SaveMedian: String;
var Sorted : TArray<Int64>;
    Current,
    Previous : Int64;
    Delta : Int64;
    Entry : TBenchmarkEntry;
    OutputName,
    Folder,
    PreviousFile,
    Status : String;
    Lines : TStringList;
    PreviousValues : TDictionary<String,Int64>;
    Percent : Double;
    Regressions : Integer;
begin
  result:='';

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

    Lines.Add('# Statistic: median of '+IntToStr(BenchmarkRepetitions)+' runs');
    Lines.Add('Test'#9'Milliseconds'#9'Previous'#9'Delta'#9'Percent'#9'Status');

    for Entry in FEntries do
    begin
      Sorted:=Copy(Entry.Samples);
      TArray.Sort<Int64>(Sorted);
      Current:=Sorted[BenchmarkRepetitions div 2];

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

    OutputName:=FormatDateTime('yyyy-mm-dd-hh-nn-ss',Now)+'-bench.txt';
    result:=TPath.Combine(Folder,OutputName);

    while TFile.Exists(result) do
    begin
      Sleep(1000);
      OutputName:=FormatDateTime('yyyy-mm-dd-hh-nn-ss',Now)+'-bench.txt';
      result:=TPath.Combine(Folder,OutputName);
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
  FRunning.Add(Name,TStopwatch.StartNew);
end;

procedure TBenchmarkSession.SetTestCounts(const ATotal, AActive: Cardinal);
begin
  FCompleteSuite:=ATotal=AActive;
end;

initialization
  SampleIni:='';
finalization
  if SampleIni<>'' then
     System.SysUtils.DeleteFile(SampleIni);
end.


