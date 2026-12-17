#!/usr/bin/env python3
"""One-time Android signing setup, run on the repository owner's own computer.
Requires Python 3, JDK keytool and an authenticated GitHub CLI (gh auth login).
No signing keys or passwords are printed or committed to Git.
"""
import base64
import hashlib
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import sys

REPO = 'Flo-Ari/Pocket-Ledger'
NAMES = ('ANDROID_KEYSTORE_BASE64','ANDROID_KEYSTORE_PASSWORD','ANDROID_KEY_ALIAS',
         'ANDROID_KEY_PASSWORD','ANDROID_SIGNER_SHA256')
HOME = Path.home()/'.pocket-ledger-signing'/'Pocket-Ledger'
KEY = HOME/'pocket-ledger.jks'
META = HOME/'signing.json'

def run(*args, **kwargs):
    return subprocess.run(args, check=True, **kwargs)

def main():
    for tool in ('gh','keytool'):
        if not shutil.which(tool):
            sys.exit(f'缺少 {tool}。请先安装 GitHub CLI 和 Java JDK。')
    run('gh','auth','status')
    existing = {x['name'] for x in json.loads(run(
        'gh','secret','list','--repo', REPO,'--json','name',capture_output=True,text=True).stdout)}
    present = set(NAMES)&existing
    if set(NAMES)<=present:
        print('签名 secrets 已配置；不会覆盖。')
    else:
        if present and not (KEY.is_file() and META.is_file()):
            sys.exit('已有部分签名 secrets，但找不到原始本地密钥。请勿生成或覆盖，先找回原密钥。')
        if KEY.exists()!=META.exists():
            sys.exit('本地签名文件不完整，请恢复备份或联系开发者；不会覆盖。')
        HOME.mkdir(parents=True,exist_ok=True,mode=0o700)
        if not KEY.exists():
            if present:
                sys.exit('检测到已有签名配置，禁止生成新密钥。')
            password=secrets.token_urlsafe(36)
            alias='pocket-ledger'
            env=dict(os.environ,POCKET_LEDGER_KEY_PASSWORD=password)
            run('keytool','-genkeypair','-storetype','JKS','-keystore',str(KEY),
                '-storepass:env','POCKET_LEDGER_KEY_PASSWORD','-keypass:env','POCKET_LEDGER_KEY_PASSWORD',
                '-alias',alias,'-keyalg','RSA','-keysize','4096','-validity','10000',
                '-dname','CN=Pocket Ledger, O=Private App',env=env)
            if os.name!='nt': KEY.chmod(0o600)
            fd=os.open(META,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600)
            with os.fdopen(fd,'w',encoding='utf-8') as f:
                json.dump({'alias':alias,'password':password},f)
        meta=json.loads(META.read_text(encoding='utf-8'))
        password=meta['password'];alias=meta['alias']
        env=dict(os.environ,POCKET_LEDGER_KEY_PASSWORD=password)
        cert=run('keytool','-exportcert','-keystore',str(KEY),'-storepass:env','POCKET_LEDGER_KEY_PASSWORD',
            '-alias',alias,env=env,capture_output=True).stdout
        values=(base64.b64encode(KEY.read_bytes()).decode(),password,alias,password,hashlib.sha256(cert).hexdigest())
        for name,value in zip(NAMES,values):
            if name in present:
                continue
            run('gh','secret','set',name,'--repo',REPO,input=value,text=True)
        print('永久签名 secrets 已配置。')
        print('请加密备份整个目录（包含私钥和密码）：', HOME)
    run('gh','workflow','run','ci.yml','--repo',REPO,'--ref','main')
    print('正式签名构建已触发；在 GitHub Actions 查看结果。')

if __name__=='__main__':
    main()
