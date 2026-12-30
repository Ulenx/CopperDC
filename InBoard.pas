Var
 StackMode : Boolean;
 StackId : Array[1..8] Of Integer;
 Thickness,GapMM,SheetG,LayerPower : Array[1..8] Of Double;
 Plating,PeakBarrel,StackDrop,StackLoss : Double;
 PlaneN,TotalN,Barrels,HotLayer,HotCell : Integer;
 Mask8,Contact8,Queue8 : Array[0..41600] Of Integer;
 Down8,Diag8,V8,R8,P8,Q8 : Array[0..41600] Of Double;
 DrillMask,OwnedPad,DistanceOut,DistanceIn : Array[0..5200] Of Integer;
 PadRemaining : Array[0..5200] Of Integer;
 OutX,OutA : Array[0..3] Of Double;
 DrillCount,SmallDrill,PadCountDC : Integer;
 BalanceDC : Double;
 ProgressOn : Boolean;
 PadOutput : Array[0..5200] Of Integer;
 TermDC : Array[0..5200] Of Integer;
 LayerHits : Array[0..32] Of Integer;
 MinXdc,MinYdc,MaxXdc,MaxYdc,Ax1,Ay1,Ax2,Ay2,Bx1,By1,Bx2,By2 : Double;
 InPads,OutPads,MissDC : Integer;
 BadDC,TestDC : Boolean;
 BoardDC, LayerDC, ContoursDC : Variant;
 NetDC, StageDC : String;
 Wdc,Hdc,LastDC,SrcDC,DstDC,Ndc,PolyDC,RegDC,ViaDC,SkippedDC,IterDC : Integer;
 StepDC,Xbase,Ybase,CurrentDC,CuDC,ResidualDC : Double;
 Cells : Array[0..5200] Of Integer;
 Nodes : Array[0..5200] Of Integer;
 Deg : Array[0..5200] Of Integer;
 Vdc : Array[0..5200] Of Double;
 Rdc : Array[0..5200] Of Double;
 Pdc : Array[0..5200] Of Double;
 Qdc : Array[0..5200] Of Double;
 Jdc : Array[0..5200] Of Double;
Function PickCopperNet(B : Variant) : String;
Var Names, It, O : Variant;
    I, J, Page : Integer;
    Ask, A, Filter, N : String;
Begin
 Result := '';
 Names := TStringList.Create;
 Try
  It := B.BoardIterator_Create;
  Try
   It.AddFilter_ObjectSet(MkSet(eNetObject));
   It.AddFilter_LayerSet(AllLayers);
   It.AddFilter_Method(eProcessAll);
   O := It.FirstPCBObject;
   While O <> Nil Do Begin
    If O.Name <> '' Then Names.Add(O.Name);
    O := It.NextPCBObject;
   End;
  Finally
   B.BoardIterator_Destroy(It);
  End;
  If Names.Count = 0 Then Begin
   ShowMessage('No board nets found. Activate the correct PCB and check the PCB Nets panel.');
   Exit;
  End;
  Names.Sort;
  Filter := ''; Page := 0;
  While True Do Begin
   Ask := 'Nets: '+IntToStr(Names.Count)+'   Search: '+Filter+#13#10;
   J := 0;
   For I := 0 To Names.Count-1 Do Begin
    N := Names.Strings[I];
    If (Filter = '') Or (Pos(UpperCase(Filter),UpperCase(N)) > 0) Then Begin
     If (J >= Page) And (J < Page+10) Then
      Ask := Ask+IntToStr(I+1)+'   '+N+#13#10;
     Inc(J);
    End;
   End;
   Ask := Ask+'Matches: '+IntToStr(J)+#13#10+'Number = select, /text = search, / = reset, > or < = page';
   A := Trim(InputBox('Copper DC - choose net',Ask,''));
   If A = '' Then Exit;
   If Copy(A,1,1) = '/' Then Begin Filter := Copy(A,2,Length(A)); Page := 0; End
   Else If A = '>' Then Begin If Page+10 < J Then Page := Page+10; End
   Else If A = '<' Then Begin If Page >= 10 Then Page := Page-10; End
   Else Begin
    I := -1;
    Try
     I := StrToInt(A)-1;
    Except
     I := -1;
    End;
    If (I>=0) And (I<Names.Count) Then Begin
     N := Names.Strings[I];
     If (Filter='') Or (Pos(UpperCase(Filter),UpperCase(N))>0) Then Begin
      Result := N;
      Exit;
     End;
    End;
    ShowMessage('Use the displayed number. To search, enter /54 or /GND.');
   End;
  End;
 Finally
  Names.Free;
 End;
End;


Function Smaller(A,B : Double) : Double;
Begin If A < B Then Result := A Else Result := B; End;

Function Larger(A,B : Double) : Double;
Begin If A > B Then Result := A Else Result := B; End;

Procedure ClearDC;
Var I : Integer;
Begin
 LastDC := Wdc*Hdc-1;
 PadOutput[0]:=0;
 For I:=0 To LastDC Do Begin
  DrillMask[I]:=0; OwnedPad[I]:=0; DistanceOut[I]:=-1; DistanceIn[I]:=-1; PadRemaining[I]:=0; TermDC[I]:=0; Cells[I]:=0; Vdc[I]:=0.0; Pdc[I]:=0.0; Rdc[I]:=0.0;
  Qdc[I]:=0.0; Jdc[I]:=0.0; Deg[I]:=0;
 End;
 For I:=0 To 3 Do Begin OutA[I]:=0.0; OutX[I]:=0.0; End;
 ProgressOn:=False; PadCountDC:=0; DrillCount:=0; SmallDrill:=0; BalanceDC:=0.0;
 InPads:=0; OutPads:=0; BadDC:=False; MissDC:=0; PolyDC:=0; RegDC:=0; SkippedDC:=0; ViaDC:=0;
End;

Function InsideDC(X,Y,X1,Y1,X2,Y2 : Double) : Boolean;
Begin
 Result:=(X>=Smaller(X1,X2)) And (X<=Larger(X1,X2)) And (Y>=Smaller(Y1,Y2)) And (Y<=Larger(Y1,Y2));
End;

Function StackIndex(L : Integer) : Integer;
Var H : Integer;
Begin
 Result:=0;
 For H:=1 To 8 Do If StackId[H]=L Then Result:=H;
End;

Function BoundsDC : Boolean;
Var It,O,BoxDC : Variant;
 L,K,CountDC : Integer;
 Msg : String;
Begin
 Result:=False; CountDC:=0; StageDC:='Net layer scan';
 For K:=0 To 32 Do LayerHits[K]:=0;
 It:=BoardDC.BoardIterator_Create;
 Try
  It.AddFilter_ObjectSet(MkSet(eViaObject,eTrackObject,ePadObject,eArcObject,eFillObject,eRegionObject,ePolyObject));
  It.AddFilter_LayerSet(AllLayers); It.AddFilter_Method(eProcessAll);
  O:=It.FirstPCBObject;
  While O<>Nil Do Begin
   If O.Net<>Nil Then If O.Net.Name=NetDC Then Begin
    L:=Ord(O.Layer);
    If O.ObjectId=eViaObject Then L:=0;
    If (L>=1) And (L<=32) Then LayerHits[L]:=LayerHits[L]+1;
    If (O.Layer=LayerDC) Or (O.Layer=eMultiLayer) Or (StackMode And (L>=0) And (L<=32)) Then Begin
     BoxDC:=O.BoundingRectangle;
     If CountDC=0 Then Begin
      MinXdc:=BoxDC.Left; MaxXdc:=BoxDC.Right; MinYdc:=BoxDC.Bottom; MaxYdc:=BoxDC.Top;
     End Else Begin
      MinXdc:=Smaller(MinXdc,BoxDC.Left); MaxXdc:=Larger(MaxXdc,BoxDC.Right);
      MinYdc:=Smaller(MinYdc,BoxDC.Bottom); MaxYdc:=Larger(MaxYdc,BoxDC.Top);
     End;
     Inc(CountDC);
    End;
   End;
   O:=It.NextPCBObject;
  End;
 Finally
  BoardDC.BoardIterator_Destroy(It);
 End;
 Msg:='Signal layer IDs / objects (shared pads excluded):'+#13#10;
 For K:=1 To 32 Do If LayerHits[K]>0 Then Msg:=Msg+' L'+IntToStr(K)+'='+IntToStr(LayerHits[K])+'  ';
 If CountDC=0 Then Begin ShowMessage(Msg+#13#10+'No objects on active layer.'); Exit; End;
 ShowMessage(Msg+#13#10+'Active ID '+IntToStr(Ord(LayerDC))+'  Net bounds (mm): '+FloatToStr(Round(CoordToMMs(MaxXdc-MinXdc)*100)/100)+' x '+FloatToStr(Round(CoordToMMs(MaxYdc-MinYdc)*100)/100)+#13#10+'Check layer IDs and copper in preview.');
 Result:=True;
End;

Procedure DrillDC(O : Variant);
Var A,B,U,V,I,J,N : Integer;
 R,X,Y : Double;
Begin
 If O.HoleSize<=0 Then Exit;
 If O.ObjectId=eViaObject Then Begin
  If (Ord(LayerDC)<Smaller(Ord(O.LowLayer),Ord(O.HighLayer))) Or
     (Ord(LayerDC)>Larger(Ord(O.LowLayer),Ord(O.HighLayer))) Then Exit;
 End;
 R:=O.HoleSize/(2.0*StepDC); X:=(O.X-Xbase)/StepDC; Y:=(O.Y-Ybase)/StepDC;
 A:=Round(Larger(1,Round(X-R)-1)); B:=Round(Smaller(Wdc-2,Round(X+R)+1));
 U:=Round(Larger(1,Round(Y-R)-1)); V:=Round(Smaller(Hdc-2,Round(Y+R)+1));
 If (A>B) Or (U>V) Then Exit;
 N:=0;
 For J:=U To V Do For I:=A To B Do Begin
  If ((I-X)*(I-X)+(J-Y)*(J-Y))<R*R Then Begin
   DrillMask[J*Wdc+I]:=1; Inc(N);
  End;
 End;
 If N=0 Then Inc(SmallDrill) Else Inc(DrillCount);
End;

Procedure ApplyDrills;
Var I : Integer;
Begin
 SrcDC:=0; DstDC:=0; MissDC:=0;
 For I:=0 To LastDC Do Begin
  If DrillMask[I]=1 Then Begin Cells[I]:=0; TermDC[I]:=0; OwnedPad[I]:=0; End;
  If TermDC[I]=1 Then SrcDC:=I;
  If TermDC[I]=2 Then DstDC:=I;
  If OwnedPad[I]>0 Then PadRemaining[OwnedPad[I]]:=PadRemaining[OwnedPad[I]]+1;
 End;
 For I:=1 To PadCountDC Do If PadRemaining[I]=0 Then Inc(MissDC);
End;

Procedure DrawPrimitive(O : Variant);
Var T,BoxDC,C,HoleDC : Variant;
 X,Y,X1,Y1,X2,Y2,DX,DY,Rad,Ang,Co,Si,A,B,Alpha,Beta,Proj,HalfX,HalfY,Len2 : Double;
 I,J,K,IX,IX2,IY,IY2,Idx,NumH,RoleDC,HitsDC : Integer;
 Hit,IsRound : Boolean;
Begin
 RoleDC:=0; HitsDC:=0; T:=O.ObjectId;
 If T=eViaObject Then Begin
  Inc(ViaDC);
  If Not StackMode Then Begin DrillDC(O); Exit; End;
  If (StackIndex(Ord(LayerDC))<Smaller(StackIndex(Ord(O.LowLayer)),StackIndex(Ord(O.HighLayer)))) Or
     (StackIndex(Ord(LayerDC))>Larger(StackIndex(Ord(O.LowLayer)),StackIndex(Ord(O.HighLayer)))) Then Exit;
  If O.Size<=0 Then Exit;
  Rad:=O.Size/2; X1:=O.X; Y1:=O.Y;
  IX:=Round(Larger(1,Round((X1-Rad-Xbase)/StepDC)-1));
  IX2:=Round(Smaller(Wdc-2,Round((X1+Rad-Xbase)/StepDC)+1));
  IY:=Round(Larger(1,Round((Y1-Rad-Ybase)/StepDC)-1));
  IY2:=Round(Smaller(Hdc-2,Round((Y1+Rad-Ybase)/StepDC)+1));
  For J:=IY To IY2 Do For I:=IX To IX2 Do Begin
   A:=(Xbase+I*StepDC-X1)/Rad; B:=(Ybase+J*StepDC-Y1)/Rad;
   If A*A+B*B<=1 Then Cells[J*Wdc+I]:=1;
  End;
  Exit;
 End;
 If O.IsKeepout Then Exit;
 If (O.Layer<>LayerDC) And (O.Layer<>eMultiLayer) Then Exit;
 StageDC:='Primitive '+IntToStr(Ord(T));
 If (T=ePadObject) And (Not StackMode) Then DrillDC(O);
 BoxDC:=O.BoundingRectangle;
 IX:=Round(Larger(1,Round((BoxDC.Left-Xbase)/StepDC)-1));
 IX2:=Round(Smaller(Wdc-2,Round((BoxDC.Right-Xbase)/StepDC)+1));
 IY:=Round(Larger(1,Round((BoxDC.Bottom-Ybase)/StepDC)-1));
 IY2:=Round(Smaller(Hdc-2,Round((BoxDC.Top-Ybase)/StepDC)+1));
 If (IX>IX2) Or (IY>IY2) Then Exit;
 If T=eRegionObject Then Begin
  StageDC:='Region.MainContour';
  If Ord(O.Kind)<>0 Then Begin Inc(SkippedDC); Exit; End;
  ContoursDC:=PCBServer.PCBContourUtilities; C:=O.MainContour; NumH:=O.HoleCount; Inc(RegDC);
 End
 Else If T=eTrackObject Then Begin
  X1:=O.X1; Y1:=O.Y1; DX:=O.X2-X1; DY:=O.Y2-Y1;
  Len2:=Larger(1.0,DX*DX+DY*DY); Rad:=O.Width/2;
 End
 Else If T=eArcObject Then Begin
  X1:=O.XCenter; Y1:=O.YCenter; Rad:=O.Radius; HalfX:=O.LineWidth/2;
  Alpha:=O.StartAngle; Beta:=O.EndAngle;
  If Beta<=Alpha Then Beta:=Beta+360;
 End
 Else If (T=ePadObject) Or (T=eFillObject) Then Begin
  Ang:=O.Rotation*0.0174532925199433; Co:=Cos(Ang); Si:=Sin(Ang);
  IsRound:=False;
  If T=ePadObject Then Begin
   X1:=O.X; Y1:=O.Y; HalfX:=O.TopXSize/2; HalfY:=O.TopYSize/2;
   IsRound:=O.TopShape=eRounded;
   If ((Not StackMode) Or (LayerDC=eTopLayer)) And InsideDC(X1,Y1,Ax1,Ay1,Ax2,Ay2) Then Begin RoleDC:=1; Inc(InPads); End;
   If ((Not StackMode) Or (LayerDC=eTopLayer)) And InsideDC(X1,Y1,Bx1,By1,Bx2,By2) Then Begin
    If RoleDC=1 Then BadDC:=True;
    RoleDC:=2; Inc(OutPads); If OutPads<=3 Then OutX[OutPads]:=X1;
   End;
   If RoleDC>0 Then Begin
    If PadCountDC>=5200 Then Begin BadDC:=True; Exit; End;
    Inc(PadCountDC); PadOutput[PadCountDC]:=0;
    If RoleDC=2 Then PadOutput[PadCountDC]:=OutPads;
   End;
   If O.Layer=eMultiLayer Then Begin
    If LayerDC=eBottomLayer Then Begin HalfX:=O.BotXSize/2; HalfY:=O.BotYSize/2; IsRound:=O.BotShape=eRounded; End
    Else If LayerDC<>eTopLayer Then Begin HalfX:=O.MidXSize/2; HalfY:=O.MidYSize/2; IsRound:=O.MidShape=eRounded; End;
   End;
  End Else Begin
   X1:=(O.X1Location+O.X2Location)/2; Y1:=(O.Y1Location+O.Y2Location)/2;
   HalfX:=Abs(O.X1Location-O.X2Location)/2; HalfY:=Abs(O.Y1Location-O.Y2Location)/2;
  End;
  If (HalfX<=0) Or (HalfY<=0) Then Exit;
 End Else Begin Inc(SkippedDC); Exit; End;
 For J:=IY To IY2 Do Begin
  Y:=Ybase+J*StepDC;
  For I:=IX To IX2 Do Begin
   Idx:=J*Wdc+I;
   If (Cells[Idx]=0) Or (RoleDC>0) Then Begin
    X:=Xbase+I*StepDC; Hit:=False;
    If T=eRegionObject Then Begin
     StageDC:='PointInContour';
     Hit:=ContoursDC.PointInContour(C,Round(X),Round(Y));
     If Hit Then For K:=0 To NumH-1 Do Begin
      HoleDC:=O.Holes[K];
      If ContoursDC.PointInContour(HoleDC,Round(X),Round(Y)) Then Hit:=False;
     End;
    End Else If T=eTrackObject Then Begin
     Proj:=Smaller(1.0,Larger(0.0,((X-X1)*DX+(Y-Y1)*DY)/Len2));
     A:=X-X1-Proj*DX; B:=Y-Y1-Proj*DY;
     Hit:=A*A+B*B<=Rad*Rad;
    End Else If T=eArcObject Then Begin
     A:=X-X1; B:=Y-Y1;
     If Abs(Sqrt(A*A+B*B)-Rad)<=HalfX Then Begin
      If A=0 Then Begin If B>=0 Then Ang:=90 Else Ang:=270; End
      Else Begin Ang:=ArcTan(B/A)*57.295779513; If A<0 Then Ang:=Ang+180; End;
      If Ang<0 Then Ang:=Ang+360;
      If Ang<Alpha Then Ang:=Ang+360;
      Hit:=(Ang>=Alpha) And (Ang<=Beta);
     End;
    End Else Begin
     A:=Abs((X-X1)*Co+(Y-Y1)*Si); B:=Abs((Y-Y1)*Co-(X-X1)*Si);
     Hit:=(A<=HalfX) And (B<=HalfY);
     If IsRound Then Hit:=(A/HalfX)*(A/HalfX)+(B/HalfY)*(B/HalfY)<=1;
    End;
    If Hit Then Begin
     Cells[Idx]:=1;
     If RoleDC>0 Then Begin
      If (TermDC[Idx]<>0) And (TermDC[Idx]<>RoleDC) Then BadDC:=True;
      If (OwnedPad[Idx]>0) And (OwnedPad[Idx]<>PadCountDC) Then BadDC:=True;
      OwnedPad[Idx]:=PadCountDC; TermDC[Idx]:=RoleDC; Inc(HitsDC);
      If RoleDC=1 Then SrcDC:=Idx Else DstDC:=Idx;
     End;
    End;
   End;
  End;
 End;
 If (RoleDC>0) And (HitsDC=0) Then Inc(MissDC);
End;

Procedure ReadCopper;
Var It,O,G,E : Variant;
Begin
 StageDC:='Board iterator';
 It:=BoardDC.BoardIterator_Create;
 Try
  It.AddFilter_ObjectSet(MkSet(eTrackObject,eViaObject,ePadObject,eArcObject,eFillObject,eRegionObject,ePolyObject));
  It.AddFilter_LayerSet(AllLayers); It.AddFilter_Method(eProcessAll);
  O:=It.FirstPCBObject;
  While O<>Nil Do Begin
   If O.Net<>Nil Then If O.Net.Name=NetDC Then Begin
    If O.ObjectId=ePolyObject Then Begin
     If O.Layer=LayerDC Then Begin
      Inc(PolyDC); StageDC:='Polygon group iterator';
      G:=O.GroupIterator_Create;
      Try
       G.AddFilter_ObjectSet(MkSet(eRegionObject,eTrackObject,eArcObject,eFillObject));
       E:=G.FirstPCBObject;
       If E=Nil Then Inc(SkippedDC);
       While E<>Nil Do Begin DrawPrimitive(E); E:=G.NextPCBObject; End;
      Finally
       O.GroupIterator_Destroy(G);
      End;
     End;
    End Else DrawPrimitive(O);
   End;
   O:=It.NextPCBObject;
  End;
 Finally
  BoardDC.BoardIterator_Destroy(It);
 End;
End;

Function ContinueDC : Boolean;
Begin
 Result:=True;
 If Not ProgressOn Then Exit;
 DCView.StatusLabel.Caption:='Iteration '+IntToStr(IterDC)+' iterations   |   cells '+IntToStr(Ndc)+'   |   residual '+FloatToStr(ResidualDC)+#13#10+'Stop with Cancel. The iteration limit is not a time estimate.';
 DCView.StatusLabel.Update;
 Application.ProcessMessages;
 Result:=(DCView.ModalResult=0) And DCView.Visible;
End;

Procedure ReachDC(I,K : Integer);
Begin
 If (Cells[K]=2) And (DistanceIn[K]<0) Then Begin
  DistanceIn[K]:=DistanceIn[I]+1; Nodes[Ndc]:=K; Inc(Ndc);
 End;
End;

Procedure SeedDC;
Var I,K : Integer;
Begin
 Ndc:=0; K:=0;
 For I:=0 To LastDC Do If TermDC[I]=1 Then Begin
  DistanceIn[I]:=0; Nodes[Ndc]:=I; Inc(Ndc);
 End;
 While K<Ndc Do Begin
  I:=Nodes[K]; ReachDC(I,I-1); ReachDC(I,I+1);
  ReachDC(I,I-Wdc); ReachDC(I,I+Wdc); Inc(K);
 End;
 For I:=0 To LastDC Do Begin
  If (Cells[I]=2) And (DistanceIn[I]<0) Then Cells[I]:=1;
  If Cells[I]=2 Then Vdc[I]:=DistanceOut[I]/(DistanceOut[I]+DistanceIn[I]);
 End;
End;

Procedure VisitDC(I,K : Integer);
Begin
 If Cells[K]=0 Then Exit;
 Deg[I]:=Deg[I]+1;
 If Cells[K]=1 Then Begin
  DistanceOut[K]:=DistanceOut[I]+1; Cells[K]:=2; Nodes[Ndc]:=K; Inc(Ndc);
 End;
End;

Function SolveDC : Boolean;
Var I,K,F : Integer;
 S,Z,D,Alpha,Beta,Fx,Fy,FlowDC,ReturnDC : Double;
Begin
 Result:=False; StageDC:='Connectivity';
 Ndc:=0; K:=0;
 For I:=0 To LastDC Do If TermDC[I]=2 Then Begin
  DistanceOut[I]:=0; Nodes[Ndc]:=I; Cells[I]:=2; Inc(Ndc);
 End;
 While K<Ndc Do Begin
  I:=Nodes[K]; VisitDC(I,I-1); VisitDC(I,I+1);
  VisitDC(I,I-Wdc); VisitDC(I,I+Wdc); Inc(K);
 End;
 For I:=0 To LastDC Do If TermDC[I]=1 Then Begin
  If Cells[I]<>2 Then Begin ShowMessage('Input pad disconnected from outputs. Check layer and pitch.'); Exit; End;
  Vdc[I]:=1.0;
 End;
 SeedDC; StageDC:='Equipotential pad solve';
 S:=0.0; IterDC:=0; F:=0;
 For I:=0 To LastDC Do If (Cells[I]=2) And (TermDC[I]=0) Then Begin
  Inc(F); Nodes[F]:=I;
  Rdc[I]:=Vdc[I-1]+Vdc[I+1]+Vdc[I-Wdc]+Vdc[I+Wdc]-Deg[I]*Vdc[I];
  Pdc[I]:=Rdc[I]; S:=S+Rdc[I]*Rdc[I];
 End;
 While (S>0.0000000001) And (IterDC<500) Do Begin
  If (IterDC Mod 5)=0 Then Begin
   ResidualDC:=Sqrt(S); If Not ContinueDC Then Exit;
  End;
  D:=0.0;
  For K:=1 To F Do Begin
   I:=Nodes[K];
   Qdc[I]:=Deg[I]*Pdc[I]-Pdc[I-1]-Pdc[I+1]-Pdc[I-Wdc]-Pdc[I+Wdc];
   D:=D+Pdc[I]*Qdc[I];
  End;
  If D<=0 Then Begin ShowMessage('Invalid conductance matrix.'); Exit; End;
  Alpha:=S/D; Z:=0.0;
  For K:=1 To F Do Begin
   I:=Nodes[K]; Vdc[I]:=Vdc[I]+Alpha*Pdc[I];
   Rdc[I]:=Rdc[I]-Alpha*Qdc[I]; Z:=Z+Rdc[I]*Rdc[I];
  End;
  Beta:=Z/S;
  For K:=1 To F Do Begin I:=Nodes[K]; Pdc[I]:=Rdc[I]+Beta*Pdc[I]; End;
  S:=Z; Inc(IterDC);
 End;
 ResidualDC:=Sqrt(S);
 If S>0.0000000001 Then Begin ShowMessage('Not converged within 500 iterations. Increase grid pitch.'); Exit; End;
 FlowDC:=0.0; ReturnDC:=0.0;
 For I:=0 To LastDC Do If TermDC[I]<>0 Then Begin
  D:=Deg[I]*Vdc[I]-Vdc[I-1]-Vdc[I+1]-Vdc[I-Wdc]-Vdc[I+Wdc];
  If TermDC[I]=1 Then FlowDC:=FlowDC+D Else ReturnDC:=ReturnDC-D;
  If TermDC[I]=2 Then Begin
   K:=PadOutput[OwnedPad[I]]; OutA[K]:=OutA[K]-D;
  End;
 End;
 If (FlowDC<=0.00000001) Or (Abs(FlowDC-ReturnDC)>FlowDC*0.001) Then Begin
  ShowMessage('No path or current balance error above 0.1%.'); Exit;
 End;
 BalanceDC:=100*Abs(FlowDC-ReturnDC)/FlowDC;
 For K:=1 To 3 Do OutA[K]:=OutA[K]*CurrentDC/FlowDC;
 For I:=0 To LastDC Do Vdc[I]:=Vdc[I]/FlowDC;
 For I:=0 To LastDC Do If Cells[I]=2 Then Begin
  Fx:=0.0; Fy:=0.0;
  If Cells[I-1]=2 Then Fx:=Abs(Vdc[I]-Vdc[I-1]);
  If Cells[I+1]=2 Then Fx:=Larger(Fx,Abs(Vdc[I]-Vdc[I+1]));
  If Cells[I-Wdc]=2 Then Fy:=Abs(Vdc[I]-Vdc[I-Wdc]);
  If Cells[I+Wdc]=2 Then Fy:=Larger(Fy,Abs(Vdc[I]-Vdc[I+Wdc]));
  Jdc[I]:=Sqrt(Fx*Fx+Fy*Fy)*CurrentDC/(CoordToMMs(StepDC)*CuDC/1000);
 End;
 Result:=True;
End;

Function PrettyDC(X : Double) : String;
Begin Result:=FloatToStr(Round(X*10000)/10000); End;

Function DCColor(RedDC, GreenDC, BlueDC : Integer) : Integer;
Begin
 Result := RedDC + GreenDC * 256 + BlueDC * 65536;
End;

Function HeatDC(X : Double) : Integer;
Var T : Double;
Begin
 T:=Smaller(1,Larger(0,X))*4;
 If T<1 Then Result:=DCColor(24,Round(65+160*T),230)
 Else If T<2 Then Result:=DCColor(24,225,Round(230-160*(T-1)))
 Else If T<3 Then Result:=DCColor(Round(24+231*(T-2)),225,70)
 Else Result:=DCColor(255,Round(225-175*(T-3)),45);
End;

Function OutputTextDC : String;
Var I,K : Integer;
 T : Double;
Begin
 Result:='Self-test: 10 squares, expected 49.2571 mV';
 If OutPads<>3 Then Exit;
 For I:=1 To 2 Do For K:=I+1 To 3 Do If OutX[K]<OutX[I] Then Begin
  T:=OutX[K]; OutX[K]:=OutX[I]; OutX[I]:=T;
  T:=OutA[K]; OutA[K]:=OutA[I]; OutA[I]:=T;
 End;
 Result:='OUT A (X ascending): '+PrettyDC(OutA[1])+'  /  '+PrettyDC(OutA[2])+'  /  '+PrettyDC(OutA[3])+'     Balance error: '+PrettyDC(BalanceDC)+'%';
End;

Procedure PresentDC(Solved : Boolean);
Var C : Variant;
 I,M,X,Y,SideDC,OffsetDC,Col,PeakIndex : Integer;
 Peak,Drop,Ratio,ColorMax : Double;
 Msg : String;
Begin
 StageDC:='Result form';
 C:=DCView.MapImage.Canvas;
 C.Brush.Color:=DCColor(13,28,42); C.Pen.Color:=C.Brush.Color;
 C.Rectangle(0,0,820,420); C.Font.Color:=16777215; C.Font.Size:=10;
 SideDC:=Trunc(Smaller(400/Wdc,340/Hdc));
 Peak:=0.0; PeakIndex:=0;
 For I:=0 To LastDC Do If Jdc[I]>Peak Then Begin Peak:=Jdc[I]; PeakIndex:=I; End;
 ColorMax:=Vdc[SrcDC]; If StackMode Then ColorMax:=StackDrop;
 Drop:=Vdc[SrcDC]*CurrentDC*17.24/CuDC; If StackMode Then Drop:=1000*StackDrop;
 DCView.InfoLabel.Caption:=NetDC+'   |   '+IntToStr(Wdc-2)+' x '+IntToStr(Hdc-2)+'   |   '+PrettyDC(CoordToMMs(StepDC))+' mm   |   '+PrettyDC(CuDC)+' um   |   '+PrettyDC(CurrentDC)+' A   |   single layer, 20 C';
 For M:=0 To 1 Do Begin
  If Solved Then Begin
   If M=0 Then Msg:='Voltage   0 - '+PrettyDC(Drop)+' mV'
   Else Msg:='Current density   0 - '+PrettyDC(Peak)+' A/mm2';
  End Else If M=0 Then Msg:='Copper / drilled area' Else Msg:='Input and output contacts';
  C.Brush.Color:=DCColor(13,28,42); C.TextOut(12+410*M,10,Msg);
  OffsetDC:=M*410+((410-Wdc*SideDC) Div 2);
  For I:=0 To LastDC Do If Cells[I]<>0 Then Begin
   X:=OffsetDC+(I Mod Wdc)*SideDC;
   Y:=36+((340-Hdc*SideDC) Div 2)+(Hdc-1-(I Div Wdc))*SideDC;
   Col:=DCColor(115,128,140);
   If Not Solved Then Col:=DCColor(199,136,65)
   Else If Cells[I]=2 Then Begin
    If M=0 Then Ratio:=Vdc[I]/Larger(0.0000000000001,ColorMax) Else Ratio:=Jdc[I]/Larger(0.00000001,Peak);
    Col:=HeatDC(Ratio);
   End;
   If (TermDC[I]=1) And (M=1) And (Not Solved) Then Col:=16777215;
   If (TermDC[I]=2) And (M=1) And (Not Solved) Then Col:=DCColor(255,188,0);
   C.Pen.Color:=Col; C.Brush.Color:=Col;
   C.Rectangle(X,Y,X+SideDC,Y+SideDC);
  End;
  If Solved Then For I:=0 To 349 Do Begin
   C.Pen.Color:=HeatDC(I/349);
   C.MoveTo(M*410+30+I,388); C.LineTo(M*410+30+I,400);
  End;
 End;
 If Solved Then Begin
  DCView.StatusLabel.Caption:='R = '+PrettyDC(Drop/CurrentDC)+' mOhm    P = '+PrettyDC(Drop*CurrentDC/1000)+' W    Cells = '+IntToStr(Ndc)+'    Iterations = '+IntToStr(IterDC)+#13#10+OutputTextDC;
  DCView.CloseBtn.Caption:='Close';
 End Else Begin
  DCView.StatusLabel.Caption:='Layer ID '+IntToStr(Ord(LayerDC))+'   Polygons '+IntToStr(PolyDC)+'   Regions '+IntToStr(RegDC)+'   Net vias ignored '+IntToStr(ViaDC)+'   Skipped '+IntToStr(SkippedDC)+#13#10+'IN pads: '+IntToStr(InPads)+'   OUT pads: '+IntToStr(OutPads)+'   Holes sampled: '+IntToStr(DrillCount)+'   Missed: '+IntToStr(SmallDrill)+'   Single layer only.';
  DCView.CloseBtn.Caption:='Solve';
 End;
 If Solved Then DCView.HintLabel.Caption:='Blue = low, red = high. Grey = inactive. Single layer only, no via transfer.'
 Else DCView.HintLabel.Caption:='White = IN, gold = OUT. Check all holes and gaps before Solve.';
 If StackMode Then Begin
  DCView.InfoLabel.Caption:=NetDC+' | ID '+IntToStr(Ord(LayerDC))+' | '+PrettyDC(CuDC)+' um | '+PrettyDC(CurrentDC)+' A | 8 layers | 20 C';
  DCView.HintLabel.Caption:='Barrels use center nodes. No hole subtraction or thermal solve. Check geometry.';
  If Solved Then Begin
   DCView.StatusLabel.Caption:='Drop '+PrettyDC(StackDrop*1000)+' mV    R '+PrettyDC(1000*StackDrop/CurrentDC)+' mOhm   W total '+PrettyDC(StackLoss)+'    W this sheet '+PrettyDC(LayerPower[StackIndex(Ord(LayerDC))])+#13#10+OutputTextDC;
  End Else Begin
   DCView.StatusLabel.Caption:='Top contacts IN '+IntToStr(InPads)+' / OUT '+IntToStr(OutPads)+'   plated links (holes): '+IntToStr(Barrels)+'   8-layer model. Verify terminals.';
  End;
 End;
 DCView.CloseBtn.Cancel:=Solved; DCView.CancelBtn.Visible:=Not Solved; DCView.ModalResult:=0;
 M:=DCView.ShowModal;
End;

Procedure CopperSelfTest;
Var I : Integer;
Begin
 StackMode:=False; NetDC:='SELF TEST / 10 squares'; Wdc:=13; Hdc:=3;
 SrcDC:=14; DstDC:=24; CurrentDC:=10; CuDC:=35; StepDC:=MMsToCoord(1);
 ClearDC;
 For I:=SrcDC To DstDC Do Cells[I]:=1;
 TermDC[SrcDC]:=1; TermDC[DstDC]:=2;
 If SolveDC Then Begin
  If Abs(Vdc[SrcDC]-10)>0.00001 Then Begin ShowMessage('Self-test failed.'); Exit; End;
  PresentDC(True);
 End;
End;

Procedure PadSelfTest;
Var I,J,K,A,B,H : Integer;
Begin
 StackMode:=False; NetDC:='3 PAD TEST'; Wdc:=35; Hdc:=23; CurrentDC:=30; CuDC:=35; StepDC:=MMsToCoord(1);
 ClearDC; OutPads:=3; InPads:=3;
 For H:=1 To 3 Do Begin
  A:=6+(H-1)*11; OutX[H]:=A; PadOutput[H]:=H;
  For J:=1 To 21 Do For I:=A-4 To A+4 Do Begin
   K:=J*Wdc+I; Cells[K]:=1; B:=(I-A)*(I-A)+(J-5)*(J-5);
   If J>=20 Then TermDC[K]:=1;
   If B<=16 Then Begin TermDC[K]:=2; OwnedPad[K]:=H; End;
   If B<=4 Then DrillMask[K]:=1;
  End;
 End;
 ApplyDrills;
 If SolveDC Then Begin
  For H:=1 To 3 Do If Abs(OutA[H]-10)>0.001 Then Begin ShowMessage('Pad test failed.'); Exit; End;
  PresentDC(True);
 End;
End;

Procedure RunCopperDC;
Var X1,Y1,X2,Y2,DX,DY,MarginDC : Integer;
 S : String;
Begin
 StackMode:=False; StageDC:='Current PCB';
 Try
  BoardDC:=PCBServer.GetCurrentPCBBoard;
  If BoardDC=Nil Then Begin ShowMessage('Activate a PCB document.'); Exit; End;
  LayerDC:=BoardDC.CurrentLayer;
  If (Ord(LayerDC)<1) Or (Ord(LayerDC)>32) Then Begin ShowMessage('Activate a positive copper signal layer first.'); Exit; End;
  StageDC:='Net selector'; NetDC:=PickCopperNet(BoardDC);
  If NetDC='' Then Exit;
  If Not BoundsDC Then Exit;
  S:=InputBox('Copper DC','DC current (A)','10'); If S='' Then Exit; CurrentDC:=StrToFloat(S);
  S:=InputBox('Copper DC','Layer copper thickness (um)','35'); If S='' Then Exit; CuDC:=StrToFloat(S);
  S:=InputBox('Copper DC','Grid pitch (um). 1000 = 1 mm','1000'); If S='' Then Exit; StepDC:=MMsToCoord(StrToFloat(S)/1000);
  If (CuDC<=0) Or (CurrentDC<=0) Or (StepDC<1) Then Begin ShowMessage('Invalid parameters.'); Exit; End;
  Wdc:=Round((MaxXdc-MinXdc)/StepDC)+6; Hdc:=Round((MaxYdc-MinYdc)/StepDC)+6;
  If (Wdc>198) Or (Hdc>170) Or (Wdc*Hdc>5200) Then Begin
   ShowMessage('Full net requires '+IntToStr(Wdc)+' x '+IntToStr(Hdc)+' cells. Increase pitch. Max 5200 cells, 198 x 170. No cropping.'); Exit;
  End;
  Xbase:=MinXdc-1.5*StepDC; Ybase:=MinYdc-1.5*StepDC;
  StageDC:='Pad group selection';
  ShowMessage('INPUT: click two opposite corners enclosing the upper pad centers. Then repeat for OUTPUT.');
  If Not BoardDC.ChooseLocation(X1,Y1,'INPUT upper group: corner 1') Then Exit;
  If Not BoardDC.ChooseLocation(X2,Y2,'INPUT upper group: opposite corner') Then Exit;
  Ax1:=X1; Ay1:=Y1; Ax2:=X2; Ay2:=Y2;
  If Not BoardDC.ChooseLocation(X1,Y1,'OUTPUT lower group: corner 1') Then Exit;
  If Not BoardDC.ChooseLocation(X2,Y2,'OUTPUT lower group: opposite corner') Then Exit;
  Bx1:=X1; By1:=Y1; Bx2:=X2; By2:=Y2;
  SrcDC:=0; DstDC:=0; ClearDC; ReadCopper; ApplyDrills;
  If BadDC Or (MissDC>0) Or (SrcDC=0) Or (DstDC=0) Then Begin
   ShowMessage('Invalid contacts. IN='+IntToStr(InPads)+' OUT='+IntToStr(OutPads)+' missed='+IntToStr(MissDC)+'. Check selection, overlapping groups or use finer pitch.'); Exit;
  End;
  If OutPads<>3 Then Begin ShowMessage('Expected 3 output pads. Found '+IntToStr(OutPads)+'. Check selection.'); Exit; End;
  PresentDC(False);
  If DCView.ModalResult<>1 Then Exit;
  StageDC:='Progress window';
  DCView.CloseBtn.Visible:=False; DCView.ModalResult:=0;
  DCView.StatusLabel.Caption:='Checking copper connectivity...';
  ProgressOn:=True;
  Try
   DCView.Show; DCView.Update;
   If Not SolveDC Then Exit;
  Finally
   ProgressOn:=False; DCView.Hide; DCView.CloseBtn.Visible:=True;
  End;
  PresentDC(True);
 Except
  ShowMessage('Copper DC stopped at: '+StageDC+'. Check numeric inputs or AD22 object support.');
 End;
End;

Function ReadStack : Boolean;
Var I,J,K : Integer;
 S,A : String;
 X : Double;
Begin
 Result:=False; StageDC:='Stack parameters';
 For I:=1 To 8 Do StackId[I]:=0;
 For J:=1 To 3 Do Begin
  If J=1 Then S:=InputBox('8 positive signal layers only','8 AD signal IDs, top to bottom, separated by ;','1;2;3;4;5;6;7;32');
  If J=2 Then S:=InputBox('Copper thickness','8 finished copper thicknesses (um), separated by ;','');
  If J=3 Then S:=InputBox('Layer separation','7 copper center spacings (um), separated by ;','');
  If S='' Then Exit;
  S:=S+';'; K:=8; If J=3 Then K:=7;
  For I:=1 To K Do Begin
   If Pos(';',S)<2 Then Begin ShowMessage('Missing stack value.'); Exit; End;
   A:=Trim(Copy(S,1,Pos(';',S)-1)); Delete(S,1,Pos(';',S));
   X:=StrToFloat(A);
   If X<=0 Then Begin ShowMessage('All values must be positive.'); Exit; End;
   If J=1 Then Begin
    StackId[I]:=StrToInt(A);
    If (StackId[I]>32) Or (StackIndex(StackId[I])<>I) Then Begin ShowMessage('Invalid or duplicate layer ID.'); Exit; End;
   End;
   If J=2 Then Begin Thickness[I]:=X; SheetG[I]:=X/17.24; End;
   If J=3 Then GapMM[I]:=X/1000;
  End;
  If S<>'' Then Begin ShowMessage('Too many stack values.'); Exit; End;
 End;
 If (StackId[1]<>1) Or (StackId[8]<>32) Then Begin ShowMessage('Expected top ID 1 and bottom ID 32.'); Exit; End;
 S:=InputBox('Plated holes','Copper plating thickness (um), one value for all barrels','');
 If S='' Then Exit;
 Plating:=StrToFloat(S)/1000;
 Result:=Plating>0;
End;

Procedure ResetStack;
Var I : Integer;
Begin
 PlaneN:=Wdc*Hdc; TotalN:=PlaneN*8; Barrels:=0;
 For I:=0 To TotalN-1 Do Begin
  Mask8[I]:=0; Contact8[I]:=0; Down8[I]:=0.0; Diag8[I]:=0.0;
  V8[I]:=0.0; R8[I]:=0.0; P8[I]:=0.0; Q8[I]:=0.0;
 End;
End;

Procedure LinkHole(O : Variant);
Var L,U,I,J,K,X,Y : Integer;
 A : Double;
Begin
 If O.HoleSize<=0 Then Exit;
 L:=1; U:=8;
 If O.ObjectId=eViaObject Then Begin
  L:=StackIndex(Ord(O.LowLayer)); U:=StackIndex(Ord(O.HighLayer));
  If L>U Then Begin I:=U; U:=L; L:=I; End;
 End Else Begin
  If O.Layer<>eMultiLayer Then Exit;
  If Not O.Plated Then Exit;
 End;
 If (L<1) Or (U<=L) Then Begin BadDC:=True; Exit; End;
 X:=Round((O.X-Xbase)/StepDC); Y:=Round((O.Y-Ybase)/StepDC);
 If (X<1) Or (Y<1) Or (X>=Wdc-1) Or (Y>=Hdc-1) Then Begin BadDC:=True; Exit; End;
 K:=Y*Wdc+X;
 A:=3.14159265358979*Plating*(CoordToMMs(O.HoleSize)+Plating);
 For J:=L To U Do Begin
  I:=(J-1)*PlaneN+K;
  If Mask8[I]=0 Then Begin BadDC:=True; Exit; End;
  If J<U Then Begin
   If Down8[I]>0 Then Begin BadDC:=True; Exit; End;
   Down8[I]:=A/(0.00001724*GapMM[J]);
  End;
 End;
 Inc(Barrels);
End;

Procedure FindLinks;
Var It,O : Variant;
Begin
 StageDC:='Barrel scan';
 It:=BoardDC.BoardIterator_Create;
 Try
  It.AddFilter_ObjectSet(MkSet(eViaObject,ePadObject)); It.AddFilter_LayerSet(AllLayers); It.AddFilter_Method(eProcessAll);
  O:=It.FirstPCBObject;
  While O<>Nil Do Begin
   If O.Net<>Nil Then If O.Net.Name=NetDC Then LinkHole(O);
   O:=It.NextPCBObject;
  End;
 Finally
  BoardDC.BoardIterator_Destroy(It);
 End;
End;

Procedure Touch8(I,J : Integer; G : Double);
Begin
 If Mask8[J]=0 Then Exit;
 Diag8[I]:=Diag8[I]+G;
 If Contact8[J]=1 Then R8[I]:=R8[I]+G;
 If Mask8[J]=1 Then Begin Mask8[J]:=2; Queue8[Ndc]:=J; Inc(Ndc); End;
End;

Function SolveStack : Boolean;
Var I,J,K,H,F : Integer;
 G,D,S,Z,A,B,Flow,Back,Loss,Delta : Double;
Begin
 Result:=False; StageDC:='8-layer topology'; Ndc:=0; K:=0;
 For I:=0 To TotalN-1 Do If Contact8[I]=2 Then Begin
  Mask8[I]:=2; Queue8[Ndc]:=I; Inc(Ndc);
 End;
 While K<Ndc Do Begin
  I:=Queue8[K]; H:=1+(I Div PlaneN); G:=SheetG[H];
  Touch8(I,I-1,G); Touch8(I,I+1,G); Touch8(I,I-Wdc,G); Touch8(I,I+Wdc,G);
  If Down8[I]>0 Then Touch8(I,I+PlaneN,Down8[I]);
  If I>=PlaneN Then If Down8[I-PlaneN]>0 Then Touch8(I,I-PlaneN,Down8[I-PlaneN]);
  Inc(K);
 End;
 F:=0; S:=0.0; IterDC:=0;
 For I:=0 To TotalN-1 Do Begin
  If Contact8[I]=1 Then Begin
   If Mask8[I]<>2 Then Begin ShowMessage('Input disconnected from all output pads.'); Exit; End;
   V8[I]:=1.0;
  End;
  If (Mask8[I]=2) And (Contact8[I]=0) Then Begin
   Queue8[F]:=I; Inc(F); P8[I]:=R8[I]/Diag8[I]; S:=S+P8[I]*R8[I];
  End;
 End;
 StageDC:='8-layer PCG';
 While (S>0.000000000001) And (IterDC<1500) Do Begin
  If (IterDC Mod 4)=0 Then Begin ResidualDC:=Sqrt(S); If Not ContinueDC Then Exit; End;
  D:=0.0;
  For K:=0 To F-1 Do Begin
   I:=Queue8[K]; G:=SheetG[1+(I Div PlaneN)];
   Q8[I]:=Diag8[I]*P8[I]-G*(P8[I-1]+P8[I+1]+P8[I-Wdc]+P8[I+Wdc]);
   If Down8[I]>0 Then Q8[I]:=Q8[I]-Down8[I]*P8[I+PlaneN];
   If I>=PlaneN Then If Down8[I-PlaneN]>0 Then Q8[I]:=Q8[I]-Down8[I-PlaneN]*P8[I-PlaneN];
   D:=D+Q8[I]*P8[I];
  End;
  If D<=0 Then Begin ShowMessage('Invalid conductance matrix.'); Exit; End;
  A:=S/D; Z:=0.0;
  For K:=0 To F-1 Do Begin
   I:=Queue8[K]; V8[I]:=V8[I]+A*P8[I]; R8[I]:=R8[I]-A*Q8[I]; Z:=Z+R8[I]*R8[I]/Diag8[I];
  End;
  B:=Z/S;
  For K:=0 To F-1 Do Begin I:=Queue8[K]; P8[I]:=R8[I]/Diag8[I]+B*P8[I]; End;
  S:=Z; Inc(IterDC);
 End;
 If S>0.000000000001 Then Begin ShowMessage('Not converged.'); Exit; End;
 Flow:=0.0; Back:=0.0;
 For K:=0 To 3 Do OutA[K]:=0.0;
 For I:=0 To TotalN-1 Do If Contact8[I]<>0 Then Begin
  G:=SheetG[1+(I Div PlaneN)];
  D:=Diag8[I]*V8[I]-G*(V8[I-1]+V8[I+1]+V8[I-Wdc]+V8[I+Wdc]);
  If Down8[I]>0 Then D:=D-Down8[I]*V8[I+PlaneN];
  If I>=PlaneN Then If Down8[I-PlaneN]>0 Then D:=D-Down8[I-PlaneN]*V8[I-PlaneN];
  If Contact8[I]=1 Then Flow:=Flow+D;
  If Contact8[I]=2 Then Begin
   Back:=Back-D; K:=PadOutput[OwnedPad[I Mod PlaneN]]; OutA[K]:=OutA[K]-D;
  End;
 End;
 If Flow<=0.00000001 Then Begin ShowMessage('No through path.'); Exit; End;
 BalanceDC:=100*Abs(Flow-Back)/Flow;
 If BalanceDC>0.1 Then Begin ShowMessage('Current mismatch above 0.1%.'); Exit; End;
 StackDrop:=CurrentDC/Flow; StackLoss:=StackDrop*CurrentDC;
 For K:=1 To 3 Do OutA[K]:=OutA[K]*StackDrop;
 For I:=0 To TotalN-1 Do V8[I]:=V8[I]*StackDrop;
 For K:=1 To 8 Do LayerPower[K]:=0.0;
 Loss:=0.0; PeakBarrel:=0.0; HotLayer:=0; HotCell:=0;
 For I:=0 To TotalN-1 Do If Mask8[I]=2 Then Begin
  H:=1+(I Div PlaneN); G:=SheetG[H]; D:=0.0;
  If Mask8[I+1]=2 Then Begin Delta:=V8[I]-V8[I+1]; D:=D+Delta*Delta*G; End;
  If Mask8[I+Wdc]=2 Then Begin Delta:=V8[I]-V8[I+Wdc]; D:=D+Delta*Delta*G; End;
  LayerPower[H]:=LayerPower[H]+D; Loss:=Loss+D;
  If Down8[I]>0 Then Begin
   Delta:=Abs(V8[I]-V8[I+PlaneN]); Loss:=Loss+Delta*Delta*Down8[I];
   If Delta*Down8[I]>PeakBarrel Then Begin PeakBarrel:=Delta*Down8[I]; HotLayer:=H; HotCell:=I Mod PlaneN; End;
  End;
 End;
 If Abs(Loss-StackLoss)>StackLoss*0.001 Then Begin ShowMessage('Power mismatch above 0.1%.'); Exit; End;
 Result:=True;
End;

Procedure ViewSheet(H : Integer);
Var I,K : Integer;
 Fx,Fy : Double;
Begin
 LayerDC:=StackId[H]; CuDC:=Thickness[H];
 For K:=0 To PlaneN-1 Do Begin
  I:=(H-1)*PlaneN+K; Cells[K]:=Mask8[I]; Jdc[K]:=0.0; Vdc[K]:=V8[I];
  If Cells[K]=2 Then Begin
   Fx:=0.0; Fy:=0.0;
   If Mask8[I-1]=2 Then Fx:=Abs(V8[I]-V8[I-1]);
   If Mask8[I+1]=2 Then Fx:=Larger(Fx,Abs(V8[I]-V8[I+1]));
   If Mask8[I-Wdc]=2 Then Fy:=Abs(V8[I]-V8[I-Wdc]);
   If Mask8[I+Wdc]=2 Then Fy:=Larger(Fy,Abs(V8[I]-V8[I+Wdc]));
   Jdc[K]:=Sqrt(Fx*Fx+Fy*Fy)*SheetG[H]*1000/(CoordToMMs(StepDC)*CuDC);
  End;
 End;
 PresentDC(True);
End;

Procedure StackSelfTest;
Var I,K : Integer;
Begin
 Wdc:=5; Hdc:=3; ClearDC; ResetStack; CurrentDC:=10;
 For K:=1 To 8 Do Begin
  SheetG[K]:=1000.0; I:=(K-1)*PlaneN+7; Mask8[I]:=1;
  If K<8 Then Down8[I]:=1000.0;
 End;
 Contact8[7]:=1; Contact8[7+7*PlaneN]:=2;
 If Not SolveStack Then Exit;
 If (Abs(StackDrop-0.07)>0.000001) Or (Abs(PeakBarrel-10)>0.0001) Then Begin ShowMessage('Series test failed.'); Exit; End;
 ResetStack;
 For K:=1 To 8 Do Begin
  I:=(K-1)*PlaneN+7; Mask8[I]:=1; Mask8[I+1]:=1;
  If K<8 Then Begin Down8[I]:=1000.0; Down8[I+1]:=1000.0; End;
 End;
 Contact8[7]:=1; Contact8[8]:=1; Contact8[7+7*PlaneN]:=2; Contact8[8+7*PlaneN]:=2;
 If Not SolveStack Then Exit;
 If (Abs(StackDrop-0.035)>0.000001) Or (Abs(PeakBarrel-5)>0.0001) Then Begin ShowMessage('Parallel test failed.'); Exit; End;
 ShowMessage('PASS: 8 layers. Series 70 mV / 10 A. Parallel 35 mV / 5 A each. Total loss '+PrettyDC(StackLoss)+' W.');
End;

Procedure RunStackDC;
Var X1,Y1,X2,Y2,DX,DY,I,H,J : Integer;
 S,Msg : String;
Begin
 StackMode:=True; StageDC:='Select board';
 Try
  BoardDC:=PCBServer.GetCurrentPCBBoard;
  If BoardDC=Nil Then Begin ShowMessage('Activate a PCB document.'); Exit; End;
  LayerDC:=eTopLayer;
  StageDC:='Net selector'; NetDC:=PickCopperNet(BoardDC);
  If NetDC='' Then Exit;
  If Not ReadStack Then Exit;
  If Not BoundsDC Then Exit;
  For DX:=1 To 32 Do If (LayerHits[DX]>0) And (StackIndex(DX)=0) Then Begin ShowMessage('Net uses a signal layer missing from stack.'); Exit; End;
  S:=InputBox('Copper DC','DC current (A)','10'); If S='' Then Exit; CurrentDC:=StrToFloat(S);
  CuDC:=Thickness[1];
  S:=InputBox('Copper DC','Grid pitch (um). 1000 = 1 mm','1000'); If S='' Then Exit; StepDC:=MMsToCoord(StrToFloat(S)/1000);
  If (CuDC<=0) Or (CurrentDC<=0) Or (StepDC<1) Then Begin ShowMessage('Invalid parameters.'); Exit; End;
  Wdc:=Round((MaxXdc-MinXdc)/StepDC)+6; Hdc:=Round((MaxYdc-MinYdc)/StepDC)+6;
  If (Wdc>198) Or (Hdc>170) Or (Wdc*Hdc>5200) Then Begin
   ShowMessage('Full net requires '+IntToStr(Wdc)+' x '+IntToStr(Hdc)+' cells. Increase pitch. Max 5200 cells, 198 x 170. No cropping.'); Exit;
  End;
  Xbase:=MinXdc-1.5*StepDC; Ybase:=MinYdc-1.5*StepDC;
  StageDC:='Pad group selection';
  ShowMessage('INPUT: click two opposite corners enclosing the upper pad centers. Then repeat for OUTPUT.');
  If Not BoardDC.ChooseLocation(X1,Y1,'INPUT upper group: corner 1') Then Exit;
  If Not BoardDC.ChooseLocation(X2,Y2,'INPUT upper group: opposite corner') Then Exit;
  Ax1:=X1; Ay1:=Y1; Ax2:=X2; Ay2:=Y2;
  If Not BoardDC.ChooseLocation(X1,Y1,'OUTPUT lower group: corner 1') Then Exit;
  If Not BoardDC.ChooseLocation(X2,Y2,'OUTPUT lower group: opposite corner') Then Exit;
  Bx1:=X1; By1:=Y1; Bx2:=X2; By2:=Y2;

  ResetStack;
  For H:=8 DownTo 1 Do Begin
   LayerDC:=StackId[H]; SrcDC:=0; DstDC:=0; ClearDC; ReadCopper; ApplyDrills;
   If BadDC Or (MissDC>0) Or (SkippedDC>0) Then Begin ShowMessage('Unsupported geometry, missed or overlapping pads on sheet '+IntToStr(H)); Exit; End;
   For I:=0 To PlaneN-1 Do Begin
    J:=(H-1)*PlaneN+I; Mask8[J]:=Cells[I]; Contact8[J]:=TermDC[I];
   End;
  End;
  If (SrcDC=0) Or (DstDC=0) Or (OutPads<>3) Then Begin ShowMessage('Top contacts: require input pads and three output pads.'); Exit; End;
  FindLinks;
  If BadDC Then Begin ShowMessage('Barrel center missed or shared by two holes. Check layer IDs and reduce pitch.'); Exit; End;
  If Barrels=0 Then Begin ShowMessage('No plated interlayer links. Use RunCopperDC for single-layer analysis.'); Exit; End;
  PresentDC(False); If DCView.ModalResult<>1 Then Exit;
  DCView.CloseBtn.Visible:=False; DCView.ModalResult:=0; ProgressOn:=True;
  Try
   DCView.Show; DCView.Update; If Not SolveStack Then Exit;
  Finally
   ProgressOn:=False; DCView.Hide; DCView.CloseBtn.Visible:=True;
  End;
  StageDC:='8-layer results';
  Msg:='Layer position / AD ID / sheet loss'+#13#10;
  For H:=1 To 8 Do Msg:=Msg+IntToStr(H)+' / '+IntToStr(StackId[H])+' / '+PrettyDC(LayerPower[H])+' W'+#13#10;
  Msg:=Msg+'Peak barrel segment: '+PrettyDC(PeakBarrel)+' A';
  If HotLayer>0 Then Msg:=Msg+'  L'+IntToStr(HotLayer)+' to L'+IntToStr(HotLayer+1)+'  grid ('+IntToStr(HotCell Mod Wdc)+','+IntToStr(HotCell Div Wdc)+')';
  H:=1;
  While (H>=1) And (H<=8) Do Begin
   ViewSheet(H);
   S:=InputBox('Layer position 1-8, empty to exit',Msg,'');
   If S='' Then Exit;
   H:=StrToInt(S);
  End;
 Except
  ShowMessage('Stopped at '+StageDC+'. Check numeric inputs and PCB objects.');
 End;
End;