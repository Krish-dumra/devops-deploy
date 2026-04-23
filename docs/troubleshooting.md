# Troubleshooting Guide

Common errors and exactly how to fix them.

---

## Backend Issues

### PM2 shows `errored`

```bash
pm2 logs backend --lines 50
```

Read the error. 90% of the time it is one of:

| Error message | Fix |
|---------------|-----|
| `Cannot find module '...'` | Run `npm install` in the backend folder |
| `ENOENT: .env` or missing env variable | Check your `.env` file exists and has all variables |
| `EADDRINUSE: port already in use` | Another process is on that port — `pm2 delete all` then restart |
| `SyntaxError` or `ReferenceError` | Wrong entry point file — ask developer what the correct file is |
| `MongooseError` or DB connection refused | Wrong `DATABASE_URL` in `.env` |

---

### 502 Bad Gateway

Nginx is running but the backend is not responding.

```bash
pm2 status              # check: is backend online?
pm2 restart backend     # try restarting it
pm2 logs backend        # read the crash reason
```

---

### `MODULE_NOT_FOUND`

```bash
cd /home/ubuntu/backend
npm install             # run this — node_modules is missing or incomplete
pm2 restart backend
```

---

## Frontend Issues

### Page refresh gives 404

Your Nginx config is missing `try_files`. Edit the config:

```bash
sudo nano /etc/nginx/sites-available/yourdomain.com
```

Inside `location /` make sure you have:
```nginx
try_files $uri $uri/ /index.html;
```

Then:
```bash
sudo nginx -t && sudo systemctl reload nginx
```

---

### API calls fail (frontend can't reach backend)

Check the frontend `.env` file:

```bash
cat /home/ubuntu/frontend/.env
```

The `VITE_API_URL` (or `REACT_APP_API_URL`) must point to your live domain, not `localhost`. Example:

```
VITE_API_URL=https://yourdomain.com/api
```

If it's wrong, fix it and rebuild:

```bash
cd /home/ubuntu/frontend
nano .env               # fix the URL
npm run build           # rebuild with correct env
```

---

## Nginx Issues

### `nginx -t` fails

Do NOT reload Nginx if this fails. Find the typo first:

```bash
sudo nginx -t 2>&1
```

Common mistakes:
- Missing `;` at end of a line
- Wrong file path in `root` directive (does the folder exist?)
- Typo in `server_name`

Fix the config then test again:

```bash
sudo nano /etc/nginx/sites-available/yourdomain.com
sudo nginx -t
sudo systemctl reload nginx
```

---

### Nginx shows default page instead of your app

The site isn't enabled or the default site is still active.

```bash
# Enable your site
sudo ln -sf /etc/nginx/sites-available/yourdomain.com /etc/nginx/sites-enabled/

# Remove default
sudo rm -f /etc/nginx/sites-enabled/default

sudo nginx -t && sudo systemctl reload nginx
```

---

## SSL Issues

### Certbot fails — "DNS problem"

DNS is not pointing to your server yet.

```bash
# Check what IP your domain resolves to
nslookup yourdomain.com

# Check this server's public IP
curl https://api.ipify.org
```

They must match. Go to your registrar and set the A record, wait 5–15 minutes, then retry:

```bash
sudo certbot --nginx -d yourdomain.com -d www.yourdomain.com
```

---

### Certbot fails — "Connection refused" on port 80

Your cloud provider's firewall (security group) may be blocking port 80.

- **AWS**: Edit Security Group → add inbound rule for port 80
- **GCP**: Edit Firewall Rules → allow port 80
- **DigitalOcean**: UFW should handle it — check `sudo ufw status`

---

### SSL certificate expired

```bash
sudo certbot renew
sudo systemctl reload nginx
```

This should never happen because certbot sets up a cron job. Check it:

```bash
sudo cat /etc/cron.d/certbot
# or
sudo systemctl status certbot.timer
```

---

## General Debugging Commands

```bash
# See what's listening on which port
ss -tlnp | grep -E '80|443|3000|5000'

# Test if backend responds locally
curl http://localhost:5000
curl http://localhost:5000/api/health

# Follow all logs in real time
pm2 logs backend
sudo tail -f /var/log/nginx/yourdomain.com.error.log

# Restart everything cleanly
pm2 restart backend
sudo systemctl restart nginx

# Check disk space (full disk = silent failures)
df -h
```
