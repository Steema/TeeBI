// Match once, then gather columns into an exactly sized result. Keep the
// left scan order and link duplicate right keys in their original order.
procedure MatchRows(const Dest,L,R,LKey,RKey,Measure:TDataItem);
type TRowIndices=array of NativeInt;
var TextHeads:TDictionary<String,NativeInt>;
    IntHeads:TDictionary<Int64,NativeInt>;
    Links,LeftRows,RightRows:TRowIndices;
    I,J,N,Capacity:NativeInt;
    K,Value,Remaining:Int64;
    Slots:TRowIndices;
    Totals:TInt64Array;
    Target:TDataItem;
    Slot:NativeInt;

  function Number(const Col:TDataItem; const Row:NativeInt):Int64; inline;
  begin
    if Col.Kind=dkInt32 then Result:=Col.Int32Data[Row]
    else Result:=Col.Int64Data[Row];
  end;

  procedure Gather(const Source:TDataItem; const Rows:TRowIndices; const Offset:Integer);
  var C:Integer;
      A,B:TDataItem;
      X:NativeInt;
  begin
    for C:=0 to Source.Items.Count-1 do
    begin
      A:=Source.Items[C];
      B:=Dest.Items[Offset+C];
      if A.Missing.Count<>0 then
         for X:=0 to N-1 do B.CopyFrom(X,A,Rows[X])
      else
      case A.Kind of
        dkInt32: for X:=0 to N-1 do B.Int32Data[X]:=A.Int32Data[Rows[X]];
        dkInt64: for X:=0 to N-1 do B.Int64Data[X]:=A.Int64Data[Rows[X]];
         dkText: for X:=0 to N-1 do B.TextData[X]:=A.TextData[Rows[X]];
      else
        for X:=0 to N-1 do B.CopyFrom(X,A,Rows[X]);
      end;
    end;
  end;

begin
  TextHeads:=nil;
  IntHeads:=nil;
  if (LKey.Kind=dkText) and (RKey.Kind=dkText) then
     TextHeads:=TDictionary<String,NativeInt>.Create
  else if (LKey.Kind in [dkInt32,dkInt64]) and (RKey.Kind in [dkInt32,dkInt64]) then
     IntHeads:=TDictionary<Int64,NativeInt>.Create
  else
     raise ESQLParser.Create('JOIN requires two integer or two text keys');

  try
    SetLength(Links,R.Count);
    for J:=R.Count-1 downto 0 do
      if not RKey.Missing[J] then
      begin
        if TextHeads<>nil then
        begin
          if not TextHeads.TryGetValue(RKey.TextData[J],Links[J]) then Links[J]:=-1;
          TextHeads.AddOrSetValue(RKey.TextData[J],J);
        end
        else
        begin
          K:=Number(RKey,J);
          if not IntHeads.TryGetValue(K,Links[J]) then Links[J]:=-1;
          IntHeads.AddOrSetValue(K,J);
        end;
      end;

    // A SUM grouped only by right-hand fields can combine matches per
    // right row. Keep first occurrence order and all duplicate right rows.
    // Bound the sum of magnitudes so regrouping is exact even for Double.
    Remaining:=0;
    if Measure<>nil then
    begin
      SetLength(Slots,R.Count);
      SetLength(Totals,R.Count);
      Remaining:=Int64(1) shl 53;
      if Measure.Kind=dkInt32 then Remaining:=High(Integer);
    end;

    N:=0;
    Capacity:=0;
    for I:=0 to L.Count-1 do
    begin
      if LKey.Missing[I] then Continue;
      if TextHeads<>nil then
      begin
        if not TextHeads.TryGetValue(LKey.TextData[I],J) then Continue;
      end
      else if not IntHeads.TryGetValue(Number(LKey,I),J) then Continue;

      while J>=0 do
      begin
        if Measure<>nil then
        begin
          Value:=Number(Measure,I);
          if Measure.Missing[I] or (Value>Remaining) or (Value< -Remaining) then
          begin
            MatchRows(Dest,L,R,LKey,RKey,nil);
            Exit;
          end;
          Dec(Remaining,Abs(Value));
          Slot:=Slots[J];
          if Slot<>0 then
          begin
            Inc(Totals[Slot-1],Value);
            J:=Links[J];
            Continue;
          end;
          Slots[J]:=N+1;
          Totals[N]:=Value;
        end;

        if N=Capacity then
        begin
          if Capacity>High(NativeInt) div 2 then raise ESQLParser.Create('JOIN too large');
          if Capacity=0 then
          begin
            Capacity:=L.Count;
            if Capacity>65536 then Capacity:=65536;
          end
          else Capacity:=Capacity*2;
          SetLength(LeftRows,Capacity);
          SetLength(RightRows,Capacity);
        end;
        LeftRows[N]:=I;
        RightRows[N]:=J;
        Inc(N);
        J:=Links[J];
      end;
    end;
  finally
    TextHeads.Free;
    IntHeads.Free;
  end;
  Links:=nil;
  Dest.Resize(N);
  Gather(L,LeftRows,0);
  Gather(R,RightRows,L.Items.Count);
  if Measure<>nil then
  begin
    Target:=Dest.Items[L.Items.IndexOf(Measure.Name)];
    if Target.Kind=dkInt32 then
       for I:=0 to N-1 do Target.Int32Data[I]:=Totals[I]
    else
       for I:=0 to N-1 do Target.Int64Data[I]:=Totals[I];
  end;
end;

function TSQLScript.JoinSQL(const First,FromPos:Integer):String;
var L,R,LKey,RKey,Joined:TDataItem;
    LA,RA,A,B,SourceName:String;
    Tail,Last:Integer;

  function Source(out Alias:String):TDataItem;
  begin
    Resolve(Token,Result);
    if Result=nil then Result:=Tables.Items.Find(Token);
    if Result=nil then raise ESQLParser.Create('Unknown JOIN source '+Token);
    Next;
    if SameText(Token,'LEFT') or SameText(Token,'RIGHT') or SameText(Token,'FULL') or
       SameText(Token,'CROSS') or SameText(Token,'INNER') or SameText(Token,'JOIN') then
       raise ESQLParser.Create('Expected a table alias for INNER JOIN');
    Accept('AS');
    Alias:=Identifier;
  end;

  function Key(const Table:TDataItem; const Alias,Ref:String):TDataItem;
  begin
    Result:=nil;
    if SameText(Copy(Ref,1,Length(Alias)+1),Alias+'.') then
       Result:=Table.Items.Find(Copy(Ref,Length(Alias)+2,MaxInt));
    if Result=nil then raise ESQLParser.Create('Expected JOIN key for '+Alias);
  end;

  // Recognize only SELECT r.group, SUM(l.value) [AS name] ... GROUP BY
  // r.group [ORDER BY r.group]. Leave all other shapes to the full join.
  function PartialSum:TDataItem;
  var SavedP,SavedStart:Integer;
      SavedToken,Group,Ref:String;
      Col:TDataItem;

    function Qualified(const Alias:String):Boolean;
    var X:Integer;
    begin
      Result:=SameText(Copy(Token,1,Length(Alias)+1),Alias+'.');
      if Result then
         for X:=Length(Alias)+2 to Length(Token) do
           if not CharInSet(Token[X],['a'..'z','A'..'Z','0'..'9','_']) then Exit(False);
    end;

  begin
    Result:=nil;
    if (R.Count=0) or (R.Count>L.Count div 4) then Exit;
    SavedP:=P;
    SavedStart:=Start;
    SavedToken:=Token;
    try
      P:=First;
      Next;
      if not Accept('SELECT') or not Qualified(RA) then Exit;
      Group:=Token;
      Next;
      if not Accept(',') or not Accept('SUM') or not Accept('(') or
         not Qualified(LA) then Exit;
      Ref:=Token;
      Next;
      if not Accept(')') then Exit;
      if Accept('AS') then Next;
      if Start<>FromPos then Exit;
      P:=Tail;
      Next;
      if not Accept('GROUP') or not Accept('BY') or not Accept(Group) then Exit;
      if Accept('ORDER') then
      begin
        if not Accept('BY') or not Accept(Group) then Exit;
        if not Accept('ASC') then Accept('DESC');
      end;
      if Start<>Last then Exit;
      Col:=Key(L,LA,Ref);
      if Col.Kind in [dkInt32,dkInt64] then Result:=Col;
    finally
      P:=SavedP;
      Start:=SavedStart;
      Token:=SavedToken;
    end;
  end;

  function FieldName(const Alias,Name:String; const Other:TDataItem):String;
  begin
    if Other.Items.Find(Name)=nil then Result:=Name else Result:=Alias+'_'+Name;
  end;

  procedure Fields(const Table,Other:TDataItem; const Alias:String);
  var C:Integer;
      Col:TDataItem;
      Name:String;
  begin
    for C:=0 to Table.Items.Count-1 do
    begin
      Col:=Table.Items[C];
      Name:=FieldName(Alias,Col.Name,Other);
      if Joined.Items.Find(Name)<>nil then raise ESQLParser.Create('Duplicate JOIN column '+Name);
      Joined.Items.Add(Name,Col.Kind);
    end;
  end;

  // Rewrite only qualified identifiers, preserving literals and operators.
  function Rewrite(const Text:String):String;
  var I,J:Integer;
      S,Q:String;
      Quote:Char;
  begin
    Result:='';
    I:=1;
    while I<=Length(Text) do
    begin
      J:=I;
      if CharInSet(Text[I],['''','"','[','`']) then
      begin
        Quote:=Text[I];
        if Quote='[' then Quote:=']';
        Inc(I);
        while (I<=Length(Text)) and (Text[I]<>Quote) do Inc(I);
        Inc(I);
      end
      else if CharInSet(Text[I],['a'..'z','A'..'Z','_']) then
      begin
        while (I<=Length(Text)) and CharInSet(Text[I],['a'..'z','A'..'Z','0'..'9','_']) do Inc(I);
        if (I<=Length(Text)) and (Text[I]='.') then
        begin
          Q:=Copy(Text,J,I-J);
          Inc(I);
          while (I<=Length(Text)) and CharInSet(Text[I],['a'..'z','A'..'Z','0'..'9','_']) do Inc(I);
          S:=Copy(Text,J,I-J);
          if SameText(Q,LA) then S:=FieldName(LA,Key(L,LA,S).Name,R)
          else if SameText(Q,RA) then S:=FieldName(RA,Key(R,RA,S).Name,L)
          else raise ESQLParser.Create('Unknown JOIN alias '+Q);
          Result:=Result+S;
          Continue;
        end;
      end
      else Inc(I);
      Result:=Result+Copy(Text,J,I-J);
    end;
  end;

begin
  P:=FromPos;
  Next;
  Expect('FROM');
  L:=Source(LA);
  Accept('INNER');
  Expect('JOIN');
  R:=Source(RA);
  if SameText(LA,RA) then raise ESQLParser.Create('Duplicate JOIN alias '+LA);
  Expect('ON');
  A:=Token;
  Next;
  Expect('=');
  B:=Token;
  Next;
  if SameText(Copy(A,1,Length(LA)+1),LA+'.') then
  begin
    LKey:=Key(L,LA,A);
    RKey:=Key(R,RA,B);
  end
  else
  begin
    LKey:=Key(L,LA,B);
    RKey:=Key(R,RA,A);
  end;
  if (Token<>'') and (Token<>';') and not SameText(Token,'WHERE') and
     not SameText(Token,'GROUP') and not SameText(Token,'ORDER') and
     not SameText(Token,'LIMIT') then raise ESQLParser.Create('Unsupported JOIN clause '+Token);
  Tail:=Start;
  while (Token<>'') and (Token<>';') do
  begin
    if SameText(Token,'JOIN') then raise ESQLParser.Create('Only one JOIN is supported');
    Next;
  end;
  Last:=Start;
  SourceName:='JoinedRows';
  if Files=nil then Files:=TDataItem.Create;
  Joined:=TDataItem.Create(True);
  Files.Items.Add(Joined);
  Joined.Name:=SourceName;
  FJoined:=Joined;
  Fields(L,R,LA);
  Fields(R,L,RA);
  Result:=Rewrite(Copy(SQL,First,FromPos-First))+' FROM '+SourceName+' '+
          Rewrite(Copy(SQL,Tail,Last-Tail));
  MatchRows(Joined,L,R,LKey,RKey,PartialSum);
end;
