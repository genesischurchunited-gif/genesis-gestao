"""Modelo de custódia e recibo. Exclusivo para SQLite local descartável."""
import concurrent.futures
import pathlib
import sqlite3
import tempfile

def reconhecer(db, sujeito, sessao, fator):
    db.execute("begin immediate")
    try:
        provas = db.execute("""
            select ato from prova_fixture
            where titular=? and sessao=? and destino='fixture-homologa'
              and vigente=1 and historico_completo=1 and revogada=0
        """, (sujeito, sessao)).fetchall()
        if not fator or len(provas) != 1:
            raise ValueError("origem, sessão ou fator")
        ato = provas[0][0]
        anterior = db.execute("select ato,titular,recibo from recibo where unico=1").fetchone()
        if anterior:
            if anterior[:2] != (ato, sujeito):
                raise ValueError("reconhecimento divergente")
            resultado = anterior[2]
        else:
            if not db.execute("select habilitado from entrada").fetchone()[0]:
                raise ValueError("entrada encerrada")
            resultado = db.execute("select hex(randomblob(16))").fetchone()[0]
            db.execute("insert into recibo values(1,?,?,?)", (ato,sujeito,resultado))
            db.execute("update entrada set habilitado=0")
        db.commit()
        return resultado
    except Exception:
        db.rollback()
        raise

def teste():
    with tempfile.TemporaryDirectory() as tmp:
        path = pathlib.Path(tmp)/"fixture.sqlite"
        db = sqlite3.connect(path)
        db.executescript("""
          create table entrada(habilitado integer not null);
          insert into entrada values(1);
          create table prova_fixture(ato text,titular text,sessao text,destino text,vigente integer,historico_completo integer,revogada integer);
          create table recibo(unico integer primary key check(unico=1),ato text unique,titular text,recibo text unique);
        """)
        def nega(s='titular-fixture',sid='sessao-fixture',fator=True):
            try: reconhecer(db,s,sid,fator)
            except ValueError: return
            raise AssertionError("esperava negativa")
        nega()
        db.execute("insert into prova_fixture values('ato-fixture','titular-fixture','sessao-fixture','fixture-homologa',1,1,0)")
        db.commit()
        nega(s='divergente'); nega(sid='divergente'); nega(fator=False)
        for coluna, invalido, valido in [('vigente',0,1),('historico_completo',0,1),('revogada',1,0)]:
            db.execute(f'update prova_fixture set {coluna}=?',(invalido,)); db.commit(); nega()
            db.execute(f'update prova_fixture set {coluna}=?',(valido,)); db.commit()
        assert db.execute("select count(*) from recibo").fetchone()==(0,)
        def chamar(_):
            c=sqlite3.connect(path)
            try: return reconhecer(c,'titular-fixture','sessao-fixture',True)
            finally: c.close()
        with concurrent.futures.ThreadPoolExecutor(2) as executor:
            recibos=list(executor.map(chamar,range(2)))
        assert recibos[0]==recibos[1]
        db.execute("update entrada set habilitado=0"); db.commit()
        assert db.execute("select recibo from recibo").fetchall()==[(recibos[0],)]
        db.execute("update prova_fixture set revogada=1"); db.commit(); nega()
        assert db.execute("select count(*) from recibo").fetchone()==(1,)
        db.close()
        print("PASS negativas, recibo único entre duas conexões, encerramento preservador e replay após revogação negado")
if __name__=='__main__': teste()
