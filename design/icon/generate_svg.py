# K2 final: Glas-Scheibe mit Griffmulden. Für kleine Größen kräftigere Kanten.
def k2_final(p, mode='any'):
    if mode == 'any':
        bg = (f'<defs><linearGradient id="{p}bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#2B1B3D"/><stop offset=".55" stop-color="#7A2A14"/><stop offset="1" stop-color="#FF6A2E"/></linearGradient></defs>'
              f'<rect width="100" height="100" fill="url(#{p}bg)"/>')
        glowA, glowB, white = '#FFC247', '#FF6A2E', '#FFFFFF'
    elif mode == 'dark':
        bg = (f'<defs><linearGradient id="{p}bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#14121C"/><stop offset="1" stop-color="#05060A"/></linearGradient></defs>'
              f'<rect width="100" height="100" fill="url(#{p}bg)"/>')
        glowA, glowB, white = '#FFB23F', '#FF5A1F', '#FFFFFF'
    else:  # tinted: Graustufen auf Schwarz, iOS färbt selbst ein
        bg = '<rect width="100" height="100" fill="#000000"/>'
        glowA, glowB, white = '#BFBFBF', '#000000', '#FFFFFF'
    return bg + (
      f'<defs><radialGradient id="{p}in" cx="54" cy="56" r="31" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="{glowA}" stop-opacity=".95"/><stop offset="1" stop-color="{glowB}" stop-opacity="0"/></radialGradient>'
      f'<mask id="{p}m"><rect width="100" height="100" fill="#fff"/>'
      '<rect x="43.5" y="17.5" width="13" height="7.5" rx="3.75" fill="#000"/>'
      '<rect x="43.5" y="17.5" width="13" height="7.5" rx="3.75" fill="#000" transform="rotate(120 50 50)"/>'
      '<rect x="43.5" y="17.5" width="13" height="7.5" rx="3.75" fill="#000" transform="rotate(240 50 50)"/>'
      '<circle cx="50" cy="50" r="7.5" fill="#000"/></mask></defs>'
      f'<circle cx="52" cy="54" r="31" fill="url(#{p}in)"/>'
      f'<circle cx="50" cy="50" r="36" fill="{white}" fill-opacity=".16" mask="url(#{p}m)"/>'
      f'<g fill="none" stroke="{white}" stroke-opacity=".75" stroke-width="1.5">'
      '<rect x="43.5" y="17.5" width="13" height="7.5" rx="3.75"/>'
      '<rect x="43.5" y="17.5" width="13" height="7.5" rx="3.75" transform="rotate(120 50 50)"/>'
      '<rect x="43.5" y="17.5" width="13" height="7.5" rx="3.75" transform="rotate(240 50 50)"/></g>'
      f'<circle cx="50" cy="50" r="36" fill="none" stroke="{white}" stroke-opacity=".8" stroke-width="2"/>'
      f'<circle cx="50" cy="50" r="27" fill="none" stroke="{white}" stroke-opacity=".32" stroke-width="1.3"/>'
      f'<circle cx="50" cy="50" r="7.5" fill="none" stroke="{white}" stroke-opacity=".95" stroke-width="2.2"/>'
      f'<path d="M22 40A30 30 0 0 1 32 25" fill="none" stroke="{white}" stroke-opacity=".95" stroke-width="2.8" stroke-linecap="round"/>')

def svg(p, size, mode='any'):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 100 100" aria-hidden="true">{k2_final(p, mode)}</svg>'
