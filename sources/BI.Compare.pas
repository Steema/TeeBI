{*********************************************}
{  TeeBI Software Library                     }
{  Data comparison                            }
{  Copyright (c) 2015-2026 by Steema Software }
{  All Rights Reserved                        }
{*********************************************}
unit BI.Compare;

interface

{
  TDataCompare methods
}

uses
  BI.DataItem, BI.Arrays;

type
  TBaseDifferences=class(TDataItem)
  public
    Added,
    Removed,
    Modified : TDataItem;

    Constructor Create;
  end;

  TItemDifference=class(TBaseDifferences)
  public
    Item : TDataItem;

    SameKind  : Boolean;
    SameTable : Boolean;
  end;

  TRenamedItem=record
  public
    Before,
    After : TDataItem;
  end;

  TItemDifferences=class(TBaseDifferences)
  public
    Renamed  : Array of TRenamedItem;
  end;

  TDifference=class(TDataItem)
  public
    Reason : String;
    Items : TItemDifferences;
    Rows  : TBaseDifferences;

    Constructor Create;
  end;

  TRenamedData=record
  public
    Before,
    After : TDataItem;
  end;

  TDataDifferences=class(TDataItem)
  public
    Added    : TDataArray;
    Removed  : TDataArray;
    Renamed  : Array of TRenamedData;
    Modified : Array of TDifference;
  end;

  // Compare two TDataItem structures (including nested children items),
  // and return the differences both in structure and data in the Diff parameter.
  TDataCompare=record
  public
    class function Compare(const A:TDataItem; const ARow:TInteger;
                           const B:TDataItem; const BRow:TInteger): Boolean; overload; static;

    class function Compare(const Before, After: TDataItem; const ARow:TInteger): Boolean; overload; static;

    class function Compare(const A:TDataArray; const ARow:TInteger;
                           const B:TDataArray; const BRow:TInteger): Boolean; overload; static;

    class function Same(const Before,After:TDataItem; out Reason:String):Boolean; overload; static;
    class function Same(const Before,After:TDataItem):Boolean; overload; static;
    class function Same(const Before,After:TDataItem; var Diff:TDifference):Boolean; overload; static;
    class procedure Compare(const Before,After:TDataItem; const Dest:TDataItem); overload; static;
  end;

implementation

uses
  System.SysUtils;

{ TDataCompare }

// Compare a Value

class function TDataCompare.Compare(const A:TDataItem; const ARow:TInteger;
                                    const B:TDataItem; const BRow:TInteger): Boolean;
begin
  result:=A.Missing[ARow]=B.Missing[BRow];

  if result then
  case A.Kind of
      dkInt32: result:=A.Int32Data[ARow]=B.Int32Data[BRow];
      dkInt64: result:=A.Int64Data[ARow]=B.Int64Data[BRow];
     dkSingle: result:=A.SingleData[ARow]=B.SingleData[BRow];
     dkDouble: result:=A.DoubleData[ARow]=B.DoubleData[BRow];
   dkExtended: result:=A.ExtendedData[ARow]=B.ExtendedData[BRow];
       dkText: result:=A.TextData[ARow]=B.TextData[BRow];
   dkDateTime: result:=A.DateTimeData[ARow]=B.DateTimeData[BRow];
    dkBoolean: result:=A.BooleanData[ARow]=B.BooleanData[BRow];
  else
    result:=False;
  end;
end;

class function TDataCompare.Compare(const Before, After: TDataItem; const ARow:TInteger): Boolean;
begin
  result:=Compare(Before,ARow,After,ARow);
end;

type
  TDataItemAccess=class(TDataItem);

class function TDataCompare.Same(const Before, After: TDataItem): Boolean;
var Reason : String;
begin
  result:=Same(Before,After,Reason);
end;

function SameCell(const A,B:TDataItem; const Row:TInteger):Boolean;
begin
  if (Row>=A.Count) or (Row>=B.Count) then Exit(A.Count=B.Count);
  if A.Kind<>B.Kind then Exit(False);
  if A.Missing[Row] or B.Missing[Row] then Exit(A.Missing[Row]=B.Missing[Row]);
  result:=(A.Kind=TDataKind.dkUnknown) or TDataCompare.Compare(A,B,Row);
end;

class function TDataCompare.Same(const Before,After:TDataItem; out Reason:String):Boolean;

  function Check(const A,B:TDataItem; const Path:String):Boolean;
  var I : Integer;
      R : TInteger;
  begin
    if A=B then Exit(True);
    result:=False;
    if (A=nil) or (B=nil) then
       Reason:=Path+' missing item'
    else
    begin
      A.Load(A.AsTable);
      B.Load(B.AsTable);
      if A.Name<>B.Name then
         Reason:=Format('%s name "%s" <> "%s"',[Path,A.Name,B.Name])
      else if (A.Kind<>B.Kind) or (A.AsTable<>B.AsTable) or
              (A.Count<>B.Count) or (A.Items.Count<>B.Items.Count) then
         Reason:=Format('%s kind/table/rows/items %d/%d/%d/%d <> %d/%d/%d/%d',
           [Path,Ord(A.Kind),Ord(A.AsTable),A.Count,A.Items.Count,
            Ord(B.Kind),Ord(B.AsTable),B.Count,B.Items.Count])
      else
      begin
        R:=0;
        while R<A.Count do
        begin
          if not SameCell(A,B,R) then
          begin
            if A.Missing[R]<>B.Missing[R] then
               Reason:=Format('%s missing at row %d',[Path,R])
            else
               Reason:=Format('%s value at row %d',[Path,R]);
            Exit;
          end;
          Inc(R);
        end;

        for I:=0 to A.Items.Count-1 do
            if not Check(A.Items[I],B.Items[I],Path+'/'+IntToStr(I)+' '+A.Items[I].Name) then
               Exit;
        result:=True;
      end;
    end;
  end;

begin
  Reason:='';
  result:=Check(Before,After,'root');
end;

class procedure TDataCompare.Compare(const Before, After, Dest: TDataItem);
var tmp : TDifference;
begin
  tmp:=TDifference.Create;
  try
    Same(Before,After,tmp);

    Dest.Items.Add(tmp.Items);
    Dest.Items.Add(tmp.Rows);
  finally
    tmp.Free;
  end;
end;

class function TDataCompare.Compare(const A: TDataArray; const ARow: TInteger;
                                    const B: TDataArray; const BRow: TInteger): Boolean;
var t : Integer;
begin
  for t:=0 to A.Count-1 do
      if not Compare(A[t],ARow,B[t],BRow) then
         Exit(False);

  result:=True;
end;

class function TDataCompare.Same(const Before, After: TDataItem; var Diff: TDifference): Boolean;

  procedure AddRow(const Dest:TDataItem; const Index:TInteger);
  begin
    Dest.Int64Data.Append(Index);
    TDataItemAccess(Dest).FCount:=Dest.Int64Data.Count;
  end;

  // A diff owns its entries. Adding the source item itself would reparent it.
  procedure AddItem(const Dest,A,B:TDataItem);
  var Entry : TItemDifference;
  begin
    Entry:=TItemDifference.Create;
    Dest.Items.Add(Entry);
    if B=nil then Entry.Item:=A else Entry.Item:=B;
    Entry.Name:=Entry.Item.Name;
    if (A<>nil) and (B<>nil) then
    begin
      Entry.SameKind:=A.Kind=B.Kind;
      Entry.SameTable:=A.AsTable=B.AsTable;
    end;
  end;

var I : Integer;
    R : TInteger;
    A,B : TDataItem;
begin
  if Diff=nil then Diff:=TDifference.Create
  else
  begin
    Diff.Items.Added.Clear;
    Diff.Items.Removed.Clear;
    Diff.Items.Modified.Clear;
    Diff.Rows.Added.Resize(0);
    Diff.Rows.Removed.Resize(0);
    Diff.Rows.Modified.Resize(0);
  end;
  result:=Same(Before,After,Diff.Reason);
  if result or (Before=nil) or (After=nil) then Exit;

  for I:=0 to Before.Items.Count-1 do
  begin
    A:=Before.Items[I];
    B:=After.Items.Find(A.Name);
    if B=nil then
       AddItem(Diff.Items.Removed,A,nil)
    else if (I>=After.Items.Count) or (After.Items[I]<>B) or not Same(A,B) then
       AddItem(Diff.Items.Modified,A,B);
  end;

  for I:=0 to After.Items.Count-1 do
  begin
    B:=After.Items[I];
    if Before.Items.Find(B.Name)=nil then
       AddItem(Diff.Items.Added,nil,B);
  end;

  R:=0;
  while (R<Before.Count) or (R<After.Count) do
  begin
    if R>=Before.Count then AddRow(Diff.Rows.Added,R)
    else if R>=After.Count then AddRow(Diff.Rows.Removed,R)
    else if not SameCell(Before,After,R) then AddRow(Diff.Rows.Modified,R)
    else if Before.AsTable and After.AsTable then
      for I:=0 to Before.Items.Count-1 do
      begin
        A:=Before.Items[I];
        B:=After.Items.Find(A.Name);
        if (B<>nil) and not SameCell(A,B,R) then
        begin
          AddRow(Diff.Rows.Modified,R);
          Break;
        end;
      end;
    Inc(R);
  end;
end;

{ TRowDifferences }

Constructor TBaseDifferences.Create;
begin
  inherited Create;

  Added:=Items.Add('Added',TDataKind.dkInt64);
  Removed:=Items.Add('Removed',TDataKind.dkInt64);
  Modified:=Items.Add('Modified',TDataKind.dkInt64);
end;

{ TDifference }

Constructor TDifference.Create;
begin
  inherited Create;

  Items:=TItemDifferences.Create;
  Items.Name:='Items';

  Rows:=TBaseDifferences.Create;
  Rows.Name:='Rows';

  inherited Items.Add(Items);
  inherited Items.Add(Rows);
end;

end.
