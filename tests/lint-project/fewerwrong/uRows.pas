unit uRows;

{ nested-try-depth: resources in a row are one level, whatever their number; anything else in between is not. }

interface

procedure InARow; // HIT unused-public-symbol
procedure WithAHandler; // HIT unused-public-symbol
procedure WithAStep; // HIT unused-public-symbol
procedure WithABranch(pMore: Boolean); // HIT unused-public-symbol
procedure WithWork; // HIT unused-public-symbol

implementation

uses
  System.SysUtils, System.Classes;

procedure InARow;
begin
  var A: TStringList:= TStringList.Create;
  try
    var B: TStringList:= TStringList.Create;
    try
      B.Sorted:= True;
      var C: TStringList:= TStringList.Create;
      try
        { the fourth }
        var D: TStringList:= TStringList.Create;
        try
          var E: TStringList:= TStringList.Create;
          try
            A.Assign(B);
            C.Assign(D);
            E.Assign(A);
          finally
            E.Free;
          end;
        finally
          D.Free;
        end;
      finally
        C.Free;
      end;
    finally
      B.Free;
    end;
  finally
    A.Free;
  end;
end;

procedure WithAHandler;
begin
  var A: TStringList:= TStringList.Create;
  try
    var B: TStringList:= TStringList.Create;
    try
      var C: TStringList:= TStringList.Create;
      try
        C.Sorted:= True;
        try // HIT nested-try-depth
          A.Assign(B);
        except
          on E: EListError do Writeln(E.Message);
        end;
      finally
        C.Free;
      end;
    finally
      B.Free;
    end;
  finally
    A.Free;
  end;
end;

procedure WithAStep;
begin
  var A: TStringList:= TStringList.Create;
  try
    var B: TStringList:= TStringList.Create;
    try
      var C: TStringList:= TStringList.Create;
      try
        var D: TStringList:= TStringList.Create;
        try // HIT nested-try-depth
          A.Assign(D);
        finally
          D.Free;
        end;
      finally
        C.Free;
      end;
      Writeln(A.Text);
    finally
      B.Free;
    end;
  finally
    A.Free;
  end;
end;

procedure WithABranch(pMore: Boolean);
begin
  var A: TStringList:= TStringList.Create;
  try
    if pMore then
    begin
      var B: TStringList:= TStringList.Create;
      try
        var C: TStringList:= TStringList.Create;
        try
          var D: TStringList:= TStringList.Create;
          try // HIT nested-try-depth
            A.Assign(D);
          finally
            D.Free;
          end;
        finally
          C.Free;
        end;
      finally
        B.Free;
      end;
    end;
  finally
    A.Free;
  end;
end;

procedure WithWork;
begin
  var A: TStringList:= TStringList.Create;
  try
    var B: TStringList:= TStringList.Create;
    try
      var C: TStringList:= TStringList.Create;
      try
        A.Assign(B);
        B.Assign(C);
        C.Sorted:= True;
        var D: TStringList:= TStringList.Create;
        try // HIT nested-try-depth
          A.Assign(D);
        finally
          D.Free;
        end;
      finally
        C.Free;
      end;
    finally
      B.Free;
    end;
  finally
    A.Free;
  end;
end;

end.
