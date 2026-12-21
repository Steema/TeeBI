program ExplorerCheck;
{$APPTYPE CONSOLE}
uses System.SysUtils, Vcl.Forms, VCLBI.Visualizer, BI.DataItem, BI.Arrays, BI.Analyzer, BI.Drill, BI.Summary, DrillHost in 'DrillHost.pas' {ComposerHost}, DrillChartForm in 'DrillChartForm.pas' {DrillForm}, DrillExplorerForm in 'DrillExplorerForm.pas' {Explorer};

type TCheck=class helper for TExplorer
  procedure Run;
end;

procedure CheckRoutes;
var DB,A,B,C:TDataItem;
    Tables:TDataArray;
begin
  DB:=TDataItem.Create(False);
  try
    A:=TDataItem.Create(True);
    DB.Items.Add(A);
    C:=TDataItem.Create(True);
    DB.Items.Add(C);
    B:=TDataItem.Create(True);
    DB.Items.Add(B);
    A.Items.Add('ID',dkInt32);
    A.Items.Add('Branch',dkText);
    B.Items.Add('ID',dkInt32);
    B.Items.Add('A',dkInt64).Master:=A['ID'];
    B.Items.Add('Branch',dkText).Master:=A['Branch'];
    C.Items.Add('B',dkDouble).Master:=B['ID'];
    Tables:=TBIDrill.DetailTables(A);
    if (Length(Tables)<>3) or (Tables[1]<>B) or (Tables[2]<>C) then
      raise Exception.Create('Composite route');
    C.Items.Add('Other',dkInt32).Master:=A['ID'];
    if Length(TBIDrill.DetailTables(A))<>2 then raise Exception.Create('Diamond');
    C['Other'].Master:=nil;
    B.Items.Add('Cycle',dkInt32).Master:=C['Other'];
    if Length(TBIDrill.DetailTables(A))<>1 then raise Exception.Create('Cycle');
    B['Cycle'].Master:=A['ID'];
    if Length(TBIDrill.DetailTables(A))<>1 then raise Exception.Create('Parallel keys');
  finally
    DB.Free;
  end;
end;

procedure CheckKeys(Kind:TDataKind);
var Master,Detail,K,F:TDataItem;
    Rows:TNativeIntArray;
begin
  Master:=TDataItem.Create(True);
  Detail:=TDataItem.Create(True);
  try
    K:=Master.Items.Add('Key',dkInt32);
    Master.Resize(2);
    K.Int32Data[0]:=7;
    K.Int32Data[1]:=1;
    F:=Detail.Items.Add('Ref',Kind);
    Detail.Resize(4);
    F.Master:=K;
    if Kind=dkInt64 then
    begin
      F.Int64Data[0]:=1;
      F.Int64Data[1]:=7;
      F.Int64Data[2]:=4294967297;
      F.Int64Data[3]:=1;
    end
    else
    begin
      F.DoubleData[0]:=1;
      F.DoubleData[1]:=7;
      F.DoubleData[2]:=1.5;
      F.DoubleData[3]:=1;
    end;
    F.Missing[3]:=True;
    Rows:=TDataItem.CreateIndexMulti([F]);
    if (Rows[0]<>1) or (Rows[1]<>0) or (Rows[2]<>-1) or (Rows[3]<>-1) then
      raise Exception.Create('Mixed key lookup');
  finally
    Detail.Free;
    Master.Free;
  end;
end;

procedure TCheck.Run;
var I:Integer;
    Host:TComposerHost;
  procedure Test; forward;

  procedure VerifyContinents;
  var Customers,Countries,Continents,Data:TDataItem;
      R,I,J,K,Expected,Total:Integer;
  begin
    Customers:=Root['Customers'];
    Countries:=Customers['Country'].Master.Parent;
    Continents:=Countries['Continent'].Master.Parent;
    Data:=Drill.Data;
    Total:=0;
    for R:=0 to Data.Count-1 do
    begin
      Expected:=0;
      for I:=0 to Customers.Count-1 do
      begin
        J:=Countries['Name'].TextData.IndexOf(Customers['Country'].TextData[I]);
        if J<0 then Continue;
        for K:=0 to Continents.Count-1 do
          if (Continents['ID'].NumberAt(K)=Countries['Continent'].NumberAt(J)) and
             (Continents['Name'].TextData[K]=Data.Items[0].TextData[R]) then Inc(Expected);
      end;
      WriteLn(Data.Items[0].TextData[R],' ',Expected,' / ',Data.Items[1].NumberAt(R):0:0);
      if Data.Items[1].NumberAt(R)<>Expected then raise Exception.Create('Continent count');
      Inc(Total,Expected);
    end;
    WriteLn('Matched ',Total,' / ',Customers.Count);
    if (Total<>71) or (Data.Count<>3) then raise Exception.Create('External groups');
  end;

  procedure VerifyShippers(const Composer:TBIComposer);
  var Shippers,Orders,Lines:TDataItem;
      S,O,L,R,J,N,LineCount,OrderCount:Integer;
      Freight,Qty,Price,Gross,Net,Expected,Actual:Double;
      C:TBIMeasureChoice;
  begin
    Shippers:=Root['Shippers'];
    if not Composer.Explore(Root) then raise Exception.Create('SQLite_Demo');
    if Composer.TableBox=nil then raise Exception.Create('No table selector');
    WriteLn('Preferred: ',Composer.TableBox.Text,' / ',Composer.TableBox.Items.CommaText);
    if Composer.TableBox.Text<>'Orders' then
      raise Exception.Create('Expected local measure and dimension');
    if Composer.TableBox.Items.IndexOf('Employees')<0 then raise Exception.Create('Self relation');
    if not Composer.DrillDown then raise Exception.Create('Initial down');
    Composer.TableBox.ItemIndex:=Composer.TableBox.Items.IndexOfObject(Shippers);
    Composer.TableBox.OnChange(Composer.TableBox);
    if Composer.DrillLevel<>0 then raise Exception.Create('Table history');
    Composer.DimensionBox.ItemIndex:=Composer.DimensionBox.Items.IndexOf('CompanyName');
    Composer.DimensionBox.OnChange(Composer.DimensionBox);
    Orders:=Root['Orders'];
    Lines:=Root['"Order Details"'];
    for S:=0 to Shippers.Count-1 do
    begin
      OrderCount:=0;
      LineCount:=0;
      Freight:=0;
      Qty:=0;
      Price:=0;
      Gross:=0;
      Net:=0;
      for O:=0 to Orders.Count-1 do
        if Orders['ShipVia'].NumberAt(O)=Shippers['ShipperID'].NumberAt(S) then
        begin
          Inc(OrderCount);
          Freight:=Freight+Orders['Freight'].NumberAt(O);
          for L:=0 to Lines.Count-1 do
            if Lines['OrderID'].NumberAt(L)=Orders['OrderID'].NumberAt(O) then
            begin
              Inc(LineCount);
              Qty:=Qty+Lines['Quantity'].NumberAt(L);
              Price:=Price+Lines['UnitPrice'].NumberAt(L);
              Gross:=Gross+Lines['Quantity'].NumberAt(L)*Lines['UnitPrice'].NumberAt(L);
              Net:=Net+Lines['Quantity'].NumberAt(L)*Lines['UnitPrice'].NumberAt(L)*
                       (1-Lines['Discount'].NumberAt(L));
            end;
        end;
      N:=0;
      for J:=0 to High(Choices) do
      begin
        C:=Choices[J];
        if Measures.Items.IndexOf(C.Caption)<>J then raise Exception.Create('Duplicate '+C.Caption);
        if C.Discount<>nil then Expected:=Net
        else if C.UnitPrice<>nil then Expected:=Gross
        else if C.Field=Orders then Expected:=OrderCount
        else if C.Field=Orders['Freight'] then Expected:=Freight
        else if C.Field=Lines then Expected:=LineCount
        else if C.Field=Lines['Quantity'] then Expected:=Qty
        else if C.Field=Lines['UnitPrice'] then Expected:=Price/LineCount
        else Continue;
        Inc(N);
        Composer.MeasureBox.ItemIndex:=J;
        Composer.MeasureBox.OnChange(Composer.MeasureBox);
        R:=Composer.Data.Items[0].TextData.IndexOf(Shippers['CompanyName'].TextData[S]);
        if (R<0) or (Abs(Composer.Data.Items[1].NumberAt(R)-Expected)>0.00001) then
          raise Exception.Create('Composer '+C.Caption);
        Measures.ItemIndex:=J;
        Explore(Measures);
        if (S=0) and (C.Formula<>'') then
        begin
          if Target.Items.Count=0 then raise Exception.Create('No detail dimensions');
          Test;
        end;
        if Drill.Data.Count<>Shippers.Count then raise Exception.Create(C.Caption);
        R:=Drill.Data.Items[0].TextData.IndexOf(Shippers['CompanyName'].TextData[S]);
        if R<0 then raise Exception.Create('Missing shipper');
        Actual:=Drill.Data.Items[1].NumberAt(R);
        if Abs(Actual-Expected)>0.00001 then
          raise Exception.CreateFmt('%s: %f <> %f',[C.Caption,Actual,Expected]);
      end;
      if N<>7 then raise Exception.Create('Missing measures');
      WriteLn(Shippers['CompanyName'].TextData[S],': ',OrderCount,' / ',LineCount,' / ',Net:0:2);
    end;
  end;

  procedure Test;
  begin
    WriteLn(Sources.Text,' ',Tables.Text,' ',Dims.Text,' ',Measures.Text,' ',Target.Text);
    if (Drill=nil) or (Drill.Data.Count=0) then raise Exception.Create('empty');
    if Target.Items.Count>0 then
    begin
      Pending:=0;
      Perform($802A,0,0);
      if Drill.Level<>1 then raise Exception.Create('down');
      Change(Back);
      if Drill.Level<>0 then raise Exception.Create('up');
    end;
  end;
begin
  Test;
  if Dims.Items.IndexOf('Continents.Name')>=0 then raise Exception.Create('Ambiguous country');
  Dims.ItemIndex:=Dims.Items.IndexOf('Customers.City');
  Explore(nil);
  Test;
  Dims.ItemIndex:=Dims.Items.IndexOf('ShipCity');
  Explore(nil);
  Test;
  Tables.ItemIndex:=Tables.Items.IndexOf('"Order Details"');
  AnalyzeTable(nil);
  Test;
  Tables.ItemIndex:=Tables.Items.IndexOf('Shippers');
  AnalyzeTable(nil);
  Dims.ItemIndex:=Dims.Items.IndexOf('CompanyName');
  Explore(nil);
  Host:=TComposerHost.Create(nil);
  try
    VerifyShippers(Host.Composer);
  finally
    Host.Free;
  end;
  Tables.ItemIndex:=Tables.Items.IndexOf('Customers');
  AnalyzeTable(nil);
  if Dims.Items.IndexOf('Countries.Capital')<0 then raise Exception.Create('External capital');
  Dims.ItemIndex:=Dims.Items.IndexOf('Continents.Name');
  if Dims.ItemIndex<0 then raise Exception.Create('External continent');
  Explore(nil);
  Test;
  VerifyContinents;
  CheckRoutes;
  CheckKeys(dkInt64);
  CheckKeys(dkDouble);
  for I:=0 to Sources.Items.Count-1 do
  begin
    Sources.ItemIndex:=I;
    LoadSource(nil);
    Test;
  end;
end;

begin
  Application.Initialize;
  try
    with TExplorer.Create(nil) do
    try Run; finally Free; end;
  except on E:Exception do
    begin WriteLn(E.Message); ExitCode:=1; end;
  end;
end.


