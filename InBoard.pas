Var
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
 For I:=0 To LastDC Do Begin
  TermDC[I]:=0; Cells[I]:=0; Vdc[I]:=0.0; Pdc[I]:=0.0; Rdc[I]:=0.0;
  Qdc[I]:=0.0; Jdc[I]:=0.0; Deg[I]:=0;
 End;
 InPads:=0; OutPads:=0; BadDC:=False; MissDC:=0; PolyDC:=0; RegDC:=0; SkippedDC:=0; ViaDC:=0;
End;

Function InsideDC(X,Y,X1,Y1,X2,Y2 : Double) : Boolean;
Begin
 Result:=(X>=Smaller(X1,X2)) And (X<=Larger(X1,X2)) And (Y>=Smaller(Y1,Y2)) And (Y<=Larger(Y1,Y2));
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
  It.AddFilter_ObjectSet(MkSet(eTrackObject,ePadObject,eArcObject,eFillObject,eRegionObject,ePolyObject));
  It.AddFilter_LayerSet(AllLayers); It.AddFilter_Method(eProcessAll);
  O:=It.FirstPCBObject;
  While O<>Nil Do Begin
   If O.Net<>Nil Then If O.Net.Name=NetDC Then Begin
    L:=Ord(O.Layer);
    If (L>=1) And (L<=32) Then LayerHits[L]:=LayerHits[L]+1;
    If (O.Layer=LayerDC) Or (O.Layer=eMultiLayer) Then Begin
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
 ShowMessage(Msg+#13#10+'Active ID '+IntToStr(Ord(LayerDC))+'  Net bounds (mm): '+FloatToStr(Round(CoordToMMs(MaxXdc-MinXdc)*100)/100)+' x '+FloatToStr(Round(CoordToMMs(MaxYdc-MinYdc)*100)/100)+#13#10+'Only active layer is solved. Verify pads and copper in preview.');
 Result:=True;
End;

Procedure DrawPrimitive(O : Variant);
Var T,BoxDC,C,HoleDC : Variant;
 X,Y,X1,Y1,X2,Y2,DX,DY,Rad,Ang,Co,Si,A,B,Alpha,Beta,Proj,HalfX,HalfY,Len2 : Double;
 I,J,K,IX,IX2,IY,IY2,Idx,NumH,RoleDC,HitsDC : Integer;
 Hit,IsRound : Boolean;
Begin
 RoleDC:=0; HitsDC:=0; T:=O.ObjectId;
 If T=eViaObject Then Begin Inc(ViaDC); Exit; End;
 If O.IsKeepout Then Exit;
 If (O.Layer<>LayerDC) And (O.Layer<>eMultiLayer) Then Exit;
 StageDC:='Primitive '+IntToStr(Ord(T));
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
   If InsideDC(X1,Y1,Ax1,Ay1,Ax2,Ay2) Then Begin RoleDC:=1; Inc(InPads); End;
   If InsideDC(X1,Y1,Bx1,By1,Bx2,By2) Then Begin
    If RoleDC=1 Then BadDC:=True;
    RoleDC:=2; Inc(OutPads);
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
      TermDC[Idx]:=RoleDC; Inc(HitsDC);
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

Procedure VisitDC(I,K : Integer);
Begin
 If Cells[K]=0 Then Exit;
 Deg[I]:=Deg[I]+1;
 If Cells[K]=1 Then Begin
  Cells[K]:=2; Nodes[Ndc]:=K; Inc(Ndc);
 End;
End;

Function SolveDC : Boolean;
Var I,K,F : Integer;
 S,Z,D,Alpha,Beta,Fx,Fy,FlowDC,ReturnDC : Double;
Begin
 Result:=False; StageDC:='Connectivity';
 Ndc:=0; K:=0;
 For I:=0 To LastDC Do If TermDC[I]=2 Then Begin
  Nodes[Ndc]:=I; Cells[I]:=2; Inc(Ndc);
 End;
 While K<Ndc Do Begin
  I:=Nodes[K]; VisitDC(I,I-1); VisitDC(I,I+1);
  VisitDC(I,I-Wdc); VisitDC(I,I+Wdc); Inc(K);
 End;
 For I:=0 To LastDC Do If TermDC[I]=1 Then Begin
  If Cells[I]<>2 Then Begin ShowMessage('Input pad disconnected from outputs. Check layer and pitch.'); Exit; End;
  Vdc[I]:=1.0;
 End;
 StageDC:='Equipotential pad solve';
 S:=0.0; IterDC:=0; F:=0;
 For I:=0 To LastDC Do If (Cells[I]=2) And (TermDC[I]=0) Then Begin
  Inc(F); Nodes[F]:=I;
  Rdc[I]:=Vdc[I-1]+Vdc[I+1]+Vdc[I-Wdc]+Vdc[I+Wdc];
  Pdc[I]:=Rdc[I]; S:=S+Rdc[I]*Rdc[I];
 End;
 While (S>0.0000000001) And (IterDC<500) Do Begin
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
 End;
 If (FlowDC<=0.00000001) Or (Abs(FlowDC-ReturnDC)>FlowDC*0.001) Then Begin
  ShowMessage('No path or current balance error above 0.1%.'); Exit;
 End;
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

Procedure PresentDC(Solved : Boolean);
Var C : Variant;
 I,M,X,Y,SideDC,OffsetDC,Col,PeakIndex : Integer;
 Peak,Drop,Ratio : Double;
 Msg : String;
Begin
 StageDC:='Result form';
 C:=DCView.MapImage.Canvas;
 C.Brush.Color:=DCColor(13,28,42); C.Pen.Color:=C.Brush.Color;
 C.Rectangle(0,0,820,420); C.Font.Color:=16777215; C.Font.Size:=10;
 SideDC:=Trunc(Smaller(396/Wdc,340/Hdc));
 Peak:=0.0; PeakIndex:=0;
 For I:=0 To LastDC Do If Jdc[I]>Peak Then Begin Peak:=Jdc[I]; PeakIndex:=I; End;
 Drop:=Vdc[SrcDC]*CurrentDC*17.24/CuDC;
 DCView.InfoLabel.Caption:=NetDC+'   |   '+IntToStr(Wdc-2)+' x '+IntToStr(Hdc-2)+'   |   '+PrettyDC(CoordToMMs(StepDC))+' mm   |   '+PrettyDC(CuDC)+' um   |   '+PrettyDC(CurrentDC)+' A   |   single layer, 20 C';
 For M:=0 To 1 Do Begin
  If Solved Then Begin
   If M=0 Then Msg:='Voltage   0 - '+PrettyDC(Drop)+' mV'
   Else Msg:='Current density   0 - '+PrettyDC(Peak)+' A/mm2';
  End Else Msg:='Copper preview';
  C.Brush.Color:=DCColor(13,28,42); C.TextOut(12+410*M,10,Msg);
  OffsetDC:=M*410+((410-Wdc*SideDC) Div 2);
  For I:=0 To LastDC Do If Cells[I]<>0 Then Begin
   X:=OffsetDC+(I Mod Wdc)*SideDC;
   Y:=36+((340-Hdc*SideDC) Div 2)+(Hdc-1-(I Div Wdc))*SideDC;
   Col:=DCColor(115,128,140);
   If Not Solved Then Col:=DCColor(199,136,65)
   Else If Cells[I]=2 Then Begin
    If M=0 Then Ratio:=Vdc[I]/Vdc[SrcDC] Else Ratio:=Jdc[I]/Larger(0.00000001,Peak);
    Col:=HeatDC(Ratio);
   End;
   If (TermDC[I]=1) And ((Not Solved) Or (M=1)) Then Col:=16777215;
   If (TermDC[I]=2) And ((Not Solved) Or (M=1)) Then Col:=DCColor(255,188,0);
   C.Pen.Color:=Col; C.Brush.Color:=Col;
   C.Rectangle(X,Y,X+SideDC,Y+SideDC);
  End;
  If Solved Then For I:=0 To 349 Do Begin
   C.Pen.Color:=HeatDC(I/349);
   C.MoveTo(M*410+30+I,388); C.LineTo(M*410+30+I,400);
  End;
 End;
 If Solved Then Begin
  DCView.StatusLabel.Caption:='R = '+PrettyDC(Drop/CurrentDC)+' mOhm    P = '+PrettyDC(Drop*CurrentDC/1000)+' W    Cells = '+IntToStr(Ndc)+'    Iterations = '+IntToStr(IterDC)+#13#10+'Ideal pad groups. Single layer only. No holes, via transfer or thermal solve.';
  DCView.CloseBtn.Caption:='Close';
 End Else Begin
  DCView.StatusLabel.Caption:='Layer ID '+IntToStr(Ord(LayerDC))+'   Polygons '+IntToStr(PolyDC)+'   Regions '+IntToStr(RegDC)+'   Net vias ignored '+IntToStr(ViaDC)+'   Skipped '+IntToStr(SkippedDC)+#13#10+'IN pads: '+IntToStr(InPads)+'   OUT pads: '+IntToStr(OutPads)+'   Unsampled: '+IntToStr(MissDC)+'   Verify whole net. No via transfer.';
  DCView.CloseBtn.Caption:='Solve';
 End;
 DCView.CloseBtn.Cancel:=Solved; DCView.CancelBtn.Visible:=Not Solved; DCView.ModalResult:=0;
 M:=DCView.ShowModal;
End;

Procedure CopperSelfTest;
Var I : Integer;
Begin
 NetDC:='SELF TEST / 10 squares'; Wdc:=13; Hdc:=3;
 SrcDC:=14; DstDC:=24; CurrentDC:=10; CuDC:=35; StepDC:=MMsToCoord(1);
 ClearDC;
 For I:=SrcDC To DstDC Do Cells[I]:=1;
 TermDC[SrcDC]:=1; TermDC[DstDC]:=2;
 If SolveDC Then Begin
  If Abs(Vdc[SrcDC]-10)>0.00001 Then Begin ShowMessage('Self-test failed.'); Exit; End;
  PresentDC(True);
 End;
End;

Procedure RunCopperDC;
Var X1,Y1,X2,Y2,DX,DY,MarginDC : Integer;
 S : String;
Begin
 StageDC:='Current PCB';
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
  If (Wdc>128) Or (Hdc>108) Or (Wdc*Hdc>5200) Then Begin
   ShowMessage('Full net requires '+IntToStr(Wdc)+' x '+IntToStr(Hdc)+' cells. Increase pitch. Max 5200 cells, 128 x 108. No cropping.'); Exit;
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
  SrcDC:=0; DstDC:=0; ClearDC; ReadCopper;
  If BadDC Or (MissDC>0) Or (SrcDC=0) Or (DstDC=0) Then Begin
   ShowMessage('Invalid contacts. IN='+IntToStr(InPads)+' OUT='+IntToStr(OutPads)+' missed='+IntToStr(MissDC)+'. Check selection, overlapping groups or use finer pitch.'); Exit;
  End;
  If OutPads<>3 Then Begin ShowMessage('Expected 3 output pads. Found '+IntToStr(OutPads)+'. Check selection.'); Exit; End;
  PresentDC(False);
  If DCView.ModalResult<>1 Then Exit;
  If SolveDC Then PresentDC(True);
 Except
  ShowMessage('Copper DC stopped at: '+StageDC+'. Check numeric inputs or AD22 object support.');
 End;
End;
