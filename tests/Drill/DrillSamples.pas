unit DrillSamples;

interface

uses System.Classes, BI.DataItem;

type
  TDrillSamples=class
  private
    Folder:string;
    Containers:TStringList;
    function LoadContainer(const Name:string):TDataItem;
  public
    Names:TStringList;
    constructor Create;
    destructor Destroy; override;
    // The returned root and its external masters live until the next Load.
    function Load(const Name:string):TDataItem;
  end;

implementation

uses System.SysUtils, System.IOUtils, BI.Arrays, BI.Persist;

type TAccess=class(TDataItem);

constructor TDrillSamples.Create;
var FileName:string;
begin
  inherited;
  Containers:=TStringList.Create(True);
  Names:=TStringList.Create;
  Folder:=ExpandFileName(ExtractFilePath(ParamStr(0))+'..\..\sampledata\');
  for FileName in TDirectory.GetFiles(Folder,'*.bi') do
    if FileExists(ChangeFileExt(FileName,'.databi')) then
      Names.Add(ChangeFileExt(ExtractFileName(FileName),''));
end;

destructor TDrillSamples.Destroy;
begin
  Containers.Free;
  Names.Free;
  inherited;
end;

function TDrillSamples.Load(const Name:string):TDataItem;
begin
  if Names.IndexOf(Name)<0 then raise EArgumentException.Create(Name);
  Containers.Clear;
  result:=LoadContainer(Name);
end;

function TDrillSamples.LoadContainer(const Name:string):TDataItem;

  procedure Resolve(const Node:TDataItem);
  var F,Target:TDataItem;
      Parts:TArray<string>;
      Part:string;
      I:Integer;
  begin
    for F in Node.Items.AsArray do
    begin
      if F.Kind=dkUnknown then Resolve(F);
      if TAccess(F).IMaster.Origin.StartsWith('..|') then
      begin
        // Some nested sample tables retain paths relative to their old location.
        // Ignore missing links in memory instead of guessing another master.
        Target:=F;
        for Part in TAccess(F).IMaster.Origin.Split(['|']) do
        begin
          if Part='..' then Target:=Target.Parent
          else if Part<>'.' then Target:=Target.Items.Find(Part);
          if Target=nil then Break;
        end;
        if Target=nil then TAccess(F).IMaster.Origin:='';
        Continue;
      end;
      if not TAccess(F).IMaster.Origin.StartsWith('BISamples:|',True) then Continue;
      Parts:=TAccess(F).IMaster.Origin.Split(['|']);
      if (Length(Parts)<3) or (Names.IndexOf(Parts[1])<0) then Continue;
      Target:=LoadContainer(Parts[1]);
      for I:=2 to High(Parts) do
      begin
        Target:=Target.Items.Find(Parts[I]);
        if Target=nil then Break;
      end;
      if Target<>nil then TAccess(F).IMaster.Data:=Target;
    end;
  end;

var Index:Integer;
    FileName:string;
begin
  Index:=Containers.IndexOf(Name);
  if Index>=0 then Exit(TDataItem(Containers.Objects[Index]));
  FileName:=Folder+Names[Names.IndexOf(Name)];
  result:=TPersistence.Load(FileName+'.bi');
  // Register before following links so a return path reuses the same instance.
  Containers.AddObject(Name,result);
  TDataPersistence.Load(FileName+'.databi',result,False);
  Resolve(result);
end;

end.
